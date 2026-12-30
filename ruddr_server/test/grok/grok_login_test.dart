import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:ruddr_server/src/transcripts/chat_tail.dart'
    show TailTurnFailed;
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/resume_world.dart';
import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/grok_mirrors.dart' show grokKeepsAsAt, grokRest;

/// Grok's refused login (S318; agents.md, Auto resume, the login; S318's
/// probe): logged out, Grok stays on its own sign-in, which hc reports as
/// a block on `auth`, and the server's transcript of it stops its turn on
/// its login there, as its kit recorded it; the one check, "Log Grok in",
/// opens. Grok stays on its sign-in once its login works again, so once
/// its login's file is written, its try relaunches it on its session,
/// typing nothing into its sign-in; "Continue where you stopped." goes into
/// its new process at any login's stop, as it does for any agent, a stop
/// before any turn of its own too (S384, the coordinator's answer 2: no
/// exception for a start; S416). Launched logged out, Grok made no
/// session, so its relaunch starts one
/// under its session's name, never a resume, which would open Grok's own
/// list of sessions (S318 round 1's probe).
void main() {
  withServerpod('Grok\'s refused login', (builder, _) {
    /// The command lines [world]'s hc was asked to run for chat [chatId],
    /// in order (mechanics only).
    List<List<String>> runsFor(ResumeWorld world, int chatId) => [
      for (final (method, params) in world.chats.core.calls)
        if (method == 'terminal.run' &&
            (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
          (params['argv']! as List).cast<String>(),
    ];

    /// The terminal [world]'s hc made for chat [chatId]'s latest run
    /// (mechanics only).
    String latestTerminalOf(ResumeWorld world, int chatId) => world
        .chats
        .terminals
        .records
        .entries
        .lastWhere(
          (entry) => (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
        )
        .key;

    /// The terminals [world]'s hc was asked to end, in order (mechanics
    /// only).
    List<String> endedIn(ResumeWorld world) => [
      for (final (method, params) in world.chats.core.calls)
        if (method == 'terminal.kill') params['terminal']! as String,
    ];

    /// Whether Grok's login works, as the server reads it through Grok's
    /// whoami answering as its kit recorded it in [recording], closed after
    /// the group (mechanics only).
    Future<bool?> Function(AgentKind vendor, {String? file}) whoamiAs(
      String recording,
    ) {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.grok: Player(Kit.named('grok')).program(recording),
        },
      );
      addTearDown(accounts.close);
      return accounts.loggedIn;
    }

    /// Whether Grok's login works, as the server reads it through Grok's
    /// whoami answering as its kit recorded it logged out while [login]
    /// isn't there, and logged in once it is, as one launched logged out
    /// answers before and after you log it in (mechanics only).
    Future<bool?> Function(AgentKind vendor, {String? file}) whoamiOnceIn(
      String login,
    ) {
      final loggedIn = whoamiAs('login/logged_in.jsonl');
      final loggedOut = whoamiAs('login/logged_out.jsonl');
      return (vendor, {file}) => File(login).existsSync()
          ? loggedIn(vendor, file: file)
          : loggedOut(vendor, file: file);
    }

    /// [agent] of [world], a Grok chat's, blocked on its sign-in as hc
    /// reports it, its transcript then stopping on its login as Grok's kit
    /// recorded it (mechanics only).
    Future<void> stopsOnSignIn(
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

    /// Writes [login] at [at], moves [world]'s clock to [then], and waits
    /// for chat [chatId]'s relaunch: its terminal, which has named no
    /// session and has no status of its own yet (mechanics only).
    Future<String> relaunchOnLogin(
      ResumeWorld world,
      int chatId, {
      required String login,
      required DateTime at,
      required DateTime then,
    }) async {
      world.clock.moveTo(at);
      await File(login).writeAsString('{}');
      world.clock.moveTo(then);
      await until(
        () => runsFor(world, chatId).length == 2,
        what: 'its relaunch',
      );
      return latestTerminalOf(world, chatId);
    }

    /// [relaunchOnLogin], once chat [chatId]'s relaunch names session [session], its
    /// transcript [path], from [source], `startup` or `resume`, as the
    /// server's mirror labels a Grok terminal (TranscriptMirrors): the
    /// relaunch's terminal, no status of its own yet (mechanics only).
    Future<String> relaunchedOnLogin(
      ResumeWorld world,
      int chatId, {
      required String login,
      required DateTime at,
      required DateTime then,
      required String session,
      required String path,
      required String source,
    }) async {
      final back = await relaunchOnLogin(
        world,
        chatId,
        login: login,
        at: at,
        then: then,
      );
      await world.chats.labelSession(
        back,
        sessionId: session,
        path: path,
        source: source,
      );
      return back;
    }

    group(
      'Given a Grok agent of a project launched logged out, blocked on its sign-in as hc says, its recorded transcript stopping on its login, its session never made, as Grok\'s home holds none of it, its login\'s file not there, and Grok\'s whoami answering as its kit recorded it logged out while that file isn\'t there, and logged in once it is,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;
        late int projectId;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: whoamiOnceIn(login),
          );
          agent = await world.idleAgent('grok-login', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        test(
          'when its chat is read, '
          'then its turn stops on its login, with no next try but your check.',
          () {
            expect(
              (
                world.interruptionOf(agent.chatId)?.cause,
                world.interruptionOf(agent.chatId)?.nextTryAt,
              ),
              (InterruptionCause.login, null),
            );
          },
        );

        test(
          'when the project\'s checks are read, '
          'then one waits for you in its chat, for you to log it in.',
          () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');

            expect(
              (check?.kind, check?.state, check?.chatId),
              (DecisionKind.check, DecisionState.waiting, agent.chatId),
            );
          },
        );

        group(
          'when you log Grok in at 06:14, its login\'s file written, the clock comes to 06:14:30, and its relaunch reports in at rest,',
          () {
            late List<String> relaunch;
            late String back;

            setUpAll(() async {
              back = await relaunchedOnLogin(
                world,
                agent.chatId,
                login: login,
                at: DateTime.utc(2026, 12, 17, 6, 14),
                then: DateTime.utc(2026, 12, 17, 6, 14, 30),
                session: 'grok-login',
                path: agent.path,
                source: 'startup',
              );
              await world.status(back, 'idle');
              relaunch = runsFor(world, agent.chatId).last;
              await until(
                () => world.typedInto(back).contains(resumeNote),
                what: 'the resume note in its relaunch',
              );
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                    DecisionState.settled,
                what: 'its check settled',
              );
            });

            test(
              'then hc ran it on a new session under its session\'s name, no resume, its sign-in\'s process ended.',
              () {
                expect(
                  [
                    relaunch.contains('--resume'),
                    relaunch.skipWhile((word) => word != '-s').take(2).toList(),
                    endedIn(world),
                  ],
                  [
                    false,
                    ['-s', 'grok-login'],
                    [agent.agentId],
                  ],
                );
              },
            );

            test(
              'then "Continue where you stopped." goes into its relaunch alone, and nothing into its sign-in, as at any login\'s stop (the coordinator\'s answer 2 on S384).',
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

    /// Has [back], chat [chatId]'s relaunch, name session [session] at
    /// [path] once its tail is open with no transcript yet, as one that
    /// takes its time to come up does: its tail reads that transcript from
    /// its start then, and this completes once it told the stop there
    /// (mechanics only).
    Future<void> namesItsSessionLate(
      ResumeWorld world,
      int chatId,
      String back, {
      required String session,
      required String path,
    }) async {
      final chats = world.chats;
      await until(
        () =>
            chats.transcripts.queueEmpty(chatId) != null &&
            !chats.list.follows(chatId),
        what: 'its tail, with no transcript yet',
      );
      final told = chats.list.tailEvents.firstWhere(
        (told) => told.chatId == chatId && told.event is TailTurnFailed,
      );
      await chats.labelSession(back, sessionId: session, path: path);
      await untilDone(told, 'its tail telling the stop there');
    }

    /// Holds hc's answer to each launch in [world] from here until what
    /// this returns completes, its terminal told of meanwhile, as hc may
    /// tell it first (mechanics only).
    Completer<void> holdsLaunchAnswer(ResumeWorld world) {
      final let = Completer<void>();
      addTearDown(() {
        if (!let.isCompleted) let.complete();
      });
      final answer = world.chats.core.onCall;
      world.chats.core.onCall = (method, params) {
        final result = answer(method, params);
        return method == 'terminal.run'
            ? let.future.then((_) => result)
            : result;
      };
      return let;
    }

    /// Completes once [world]'s auto resume took each stop told by now:
    /// one of [other]'s, told after them, is held (mechanics only).
    Future<void> stopsTaken(
      ResumeWorld world,
      ({String agentId, int chatId, String path}) other,
    ) async {
      await world.writes(other.path, [
        claudeApiError(
          'lost',
          'API Error: Connection error.',
          world.clock.now(),
          error: 'server_error',
        ),
      ]);
      await until(
        () => world.interruptionOf(other.chatId) != null,
        what: 'the other agent\'s stop held',
      );
    }

    group(
      'Given a Grok agent of a project launched logged out, its transcript stopping on its login, its session never made, and its check "Log Grok in" open,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late ({String agentId, int chatId, String path}) other;
        late String login;
        late int projectId;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: whoamiOnceIn(login),
          );
          other = await world.idleAgent('grok-slow-other');
          agent = await world.idleAgent('grok-slow', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when you log Grok in at 06:14, its relaunch, on the same transcript, has that stop read before it first says it\'s idle, and its next turn gets through,',
          () {
            late String back;

            setUpAll(() async {
              back = await relaunchOnLogin(
                world,
                agent.chatId,
                login: login,
                at: DateTime.utc(2026, 12, 17, 6, 14),
                then: DateTime.utc(2026, 12, 17, 6, 14, 30),
              );
              await namesItsSessionLate(
                world,
                agent.chatId,
                back,
                session: 'grok-slow',
                path: agent.path,
              );
              await stopsTaken(world, other);
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).isNotEmpty,
                what: 'the resume note in its relaunch',
              );
              await world.writes(
                agent.path,
                Kit.named('grok').lines('transcripts/turn.jsonl'),
              );
              await until(
                () => world.interruptionOf(agent.chatId) == null,
                what: 'its interruption over as its turn gets through',
              );
            });

            test('then "Continue where you stopped." goes into it once.', () {
              expect(world.typedInto(back), [resumeNote]);
            });

            test('then its check is settled, and no other opened.', () {
              final decisions = world.decisions!;
              expect(
                (
                  decisions.decisionIn(projectId, 'login/c1')?.state,
                  decisions.decisionIn(projectId, 'login/c2'),
                ),
                (DecisionState.settled, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project launched logged out, its transcript stopping on its login, its session never made, and its check "Log Grok in" open,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late ({String agentId, int chatId, String path}) other;
        late String login;
        late int projectId;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: whoamiOnceIn(login),
          );
          other = await world.idleAgent('grok-answer-other');
          agent = await world.idleAgent('grok-answer', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when you log Grok in at 06:14, hc tells of its relaunch, on the same transcript, and has that stop read before it answers the launch, and its next turn gets through,',
          () {
            late String back;

            setUpAll(() async {
              final answer = holdsLaunchAnswer(world);
              back = await relaunchOnLogin(
                world,
                agent.chatId,
                login: login,
                at: DateTime.utc(2026, 12, 17, 6, 14),
                then: DateTime.utc(2026, 12, 17, 6, 14, 30),
              );
              await namesItsSessionLate(
                world,
                agent.chatId,
                back,
                session: 'grok-answer',
                path: agent.path,
              );
              await stopsTaken(world, other);
              answer.complete();
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).isNotEmpty,
                what: 'the resume note in its relaunch',
              );
              await world.writes(
                agent.path,
                Kit.named('grok').lines('transcripts/turn.jsonl'),
              );
              await until(
                () => world.interruptionOf(agent.chatId) == null,
                what: 'its interruption over as its turn gets through',
              );
            });

            test('then "Continue where you stopped." goes into it once.', () {
              expect(world.typedInto(back), [resumeNote]);
            });

            test('then its check is settled, and no other opened.', () {
              final decisions = world.decisions!;
              expect(
                (
                  decisions.decisionIn(projectId, 'login/c1')?.state,
                  decisions.decisionIn(projectId, 'login/c2'),
                ),
                (DecisionState.settled, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project launched logged out, its transcript stopping on its login, its session never made, and its check "Log Grok in" open,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late ({String agentId, int chatId, String path}) other;
        late String login;
        late int projectId;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: whoamiOnceIn(login),
          );
          other = await world.idleAgent('grok-quick-other');
          agent = await world.idleAgent('grok-quick', kind: AgentKind.grok);
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when you log Grok in at 06:14, its relaunch says it\'s idle and goes on before it names its transcript, the same, and its next turn gets through,',
          () {
            late String back;

            setUpAll(() async {
              back = await relaunchOnLogin(
                world,
                agent.chatId,
                login: login,
                at: DateTime.utc(2026, 12, 17, 6, 14),
                then: DateTime.utc(2026, 12, 17, 6, 14, 30),
              );
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).isNotEmpty,
                what: 'the resume note in its relaunch',
              );
              await namesItsSessionLate(
                world,
                agent.chatId,
                back,
                session: 'grok-quick',
                path: agent.path,
              );
              await stopsTaken(world, other);
              await world.writes(
                agent.path,
                Kit.named('grok').lines('transcripts/turn.jsonl'),
              );
              await until(
                () => world.interruptionOf(agent.chatId) == null,
                what: 'its interruption over as its turn gets through',
              );
            });

            test('then "Continue where you stopped." goes into it once.', () {
              expect(world.typedInto(back), [resumeNote]);
            });

            test('then its check is settled, and no other opened.', () {
              final decisions = world.decisions!;
              expect(
                (
                  decisions.decisionIn(projectId, 'login/c1')?.state,
                  decisions.decisionIn(projectId, 'login/c2'),
                ),
                (DecisionState.settled, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project launched logged out, blocked on its sign-in as hc says, its recorded transcript stopping on its login, its session never made, its login\'s file not there, and Grok\'s whoami answering as its kit recorded it logged out,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;
        late int projectId;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: whoamiAs('login/logged_out.jsonl'),
          );
          agent = await world.idleAgent(
            'grok-login-refused',
            kind: AgentKind.grok,
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when its login\'s file is written at 06:14, and the clock comes to 06:14:30,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
              await File(login).writeAsString('{}');
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
              await until(
                () => world.logLines.contains(
                  'grok\'s login file changed, and it still refuses',
                ),
                what: 'its login read again',
              );
            });

            test(
              'then its check still waits for you, and hc ran nothing more for it.',
              () {
                expect(
                  [
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                    runsFor(world, agent.chatId).length,
                  ],
                  [DecisionState.waiting, 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project launched logged out, blocked on its sign-in as hc says, its recorded transcript stopping on its login, its session never made, its login\'s file not there, and Grok\'s whoami ending with 1, "Error: login service unavailable", as with its login service out of reach,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;
        late int projectId;
        late List<String> whoami;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          whoami = [
            '/bin/sh',
            '-c',
            'echo "Error: login service unavailable" >&2; exit 1',
          ];
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: (vendor, {file}) async {
              final accounts = ProviderAccounts(logins: {vendor: whoami});
              try {
                return await accounts.loggedIn(vendor);
              } finally {
                await accounts.close();
              }
            },
          );
          agent = await world.idleAgent(
            'grok-login-unread',
            kind: AgentKind.grok,
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when its login\'s file is written at 06:14, and the clock comes to 06:14:30,',
          () {
            setUpAll(() async {
              // Its stop read it too, and failed the same way: the file's
              // read is the one after those.
              const failed =
                  'grok\'s login couldn\'t be read: Grok ended with 1: '
                  'Error: login service unavailable';
              int failedReads() =>
                  world.logLines.where((line) => line == failed).length;
              final before = failedReads();
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
              await File(login).writeAsString('{}');
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
              await until(
                () => failedReads() > before,
                what: 'its login file\'s failed read',
              );
            });

            test(
              'then its check still waits for you, and hc ran nothing more for it.',
              () {
                expect(
                  [
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                    world.interruptionOf(agent.chatId)?.nextTryAt,
                    runsFor(world, agent.chatId).length,
                  ],
                  [DecisionState.waiting, null, 1],
                );
              },
            );

            group(
              'and Grok\'s whoami then answers as its kit recorded it logged in, and the clock comes to 06:15,',
              () {
                setUpAll(() async {
                  whoami = Player(
                    Kit.named('grok'),
                  ).program('login/logged_in.jsonl');
                  world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 15));
                  await until(
                    () => runsFor(world, agent.chatId).length == 2,
                    what: 'its relaunch',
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
                  'then its login\'s file, read again, settles its check, and hc runs it again, on a new session under its session\'s name.',
                  () {
                    expect(
                      [
                        world.decisions!
                            .decisionIn(projectId, 'login/c1')
                            ?.state,
                        runsFor(world, agent.chatId).last
                            .skipWhile((word) => word != '-s')
                            .take(2)
                            .toList(),
                      ],
                      [
                        DecisionState.settled,
                        ['-s', 'grok-login-unread'],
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

    group(
      'Given a Grok agent of a project launched logged out, blocked on its sign-in as hc says, its recorded transcript stopping on its login, its session never made, its login\'s file not there, and Grok\'s whoami answering logged out while that file isn\'t there, and held once it is, its answer that it\'s logged in to come once you let it,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;
        late int projectId;
        late Completer<void> asked;
        late Completer<bool?> answer;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          asked = Completer<void>();
          answer = Completer<bool?>();
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loggedIn: (_, {file}) {
              if (!File(login).existsSync()) return Future.value(false);
              if (!asked.isCompleted) asked.complete();
              return answer.future;
            },
          );
          agent = await world.idleAgent(
            'grok-login-closing',
            kind: AgentKind.grok,
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await stopsOnSignIn(world, agent);
        });

        group(
          'when its login\'s file is written at 06:14, the clock comes to 06:14:30, and the server closes while it reads whoami, which answers then,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14));
              await File(login).writeAsString('{}');
              world.clock.moveTo(DateTime.utc(2026, 12, 17, 6, 14, 30));
              await untilDone(asked.future, 'the read of Grok\'s whoami');
              final closing = world.resume.close();
              answer.complete(true);
              await closing;
            });

            test(
              'then its check still waits for you, and hc ran nothing more for it.',
              () {
                expect(
                  [
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                    world.interruptionOf(agent.chatId)?.nextTryAt,
                    runsFor(world, agent.chatId).length,
                  ],
                  [DecisionState.waiting, null, 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent of a project at work on a turn, then blocked on its sign-in as hc says, its recorded transcript stopping on its login, its session made, as Grok\'s home holds its files as its recorded first turn left them, and its login\'s file not there,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late String login;

        setUpAll(() async {
          login = '${(await scratchFolder()).path}/auth.json';
          final home = (await scratchFolder()).path;
          await grokKeepsAsAt(home, 'grok-login-mid-turn', grokRest(1));
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 17, 6, 8, 42)),
            checks: true,
            loginFiles: {AgentKind.grok: login},
            homes: {AgentKind.grok: home},
          );
          agent = await world.idleAgent(
            'grok-login-mid-turn',
            kind: AgentKind.grok,
          );
          await world.status(agent.agentId, 'working');
          await stopsOnSignIn(world, agent);
        });

        group(
          'when you log Grok in at 06:14, its login\'s file written, the clock comes to 06:14:30, and its relaunch reports in at rest,',
          () {
            late String back;

            setUpAll(() async {
              back = await relaunchedOnLogin(
                world,
                agent.chatId,
                login: login,
                at: DateTime.utc(2026, 12, 17, 6, 14),
                then: DateTime.utc(2026, 12, 17, 6, 14, 30),
                session: 'grok-login-mid-turn',
                path: agent.path,
                source: 'resume',
              );
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).contains(resumeNote),
                what: 'the resume note in its relaunch',
              );
            });

            test('then hc ran its resume, on its session.', () {
              expect(
                runsFor(
                  world,
                  agent.chatId,
                ).last.skipWhile((word) => word != '--resume').take(2).toList(),
                ['--resume', 'grok-login-mid-turn'],
              );
            });

            test(
              'then "Continue where you stopped." goes into its relaunch, once, and nothing into its sign-in.',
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
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
