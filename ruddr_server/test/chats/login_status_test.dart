import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/credential_files.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// A login's status, read ahead (S371; agents.md, Auto resume, the login):
/// Ruddr reads each login's status where its agent tells it with no model
/// call, as Claude's `claude auth status --json` does, at each start and
/// once a day, a subscription's with its own credential. A login that's
/// out opens its check before any agent meets it, and one that runs out
/// within three days opens "Log Claude in before Dec 10" under Not
/// blocking. A login that stops an agent while its status says it works is
/// one that agent alone lost: it comes back on a new process, its session
/// as it ran, with its model and effort, and no check opens. The status is
/// read through Claude's own part (ClaudeAccount), its program a stand-in
/// that prints made-up answers in the shape Claude's prints them.
void main() {
  withServerpod('A login\'s status, read ahead', (builder, _) {
    /// Writes [file] as `claude auth status --json` prints a login's status
    /// (mechanics only): [loggedIn], and its login running out at
    /// [expiresAt], with the account's own fields, all made up.
    Future<void> printsStatus(
      String file, {
      required bool loggedIn,
      DateTime? expiresAt,
    }) => File(file).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'loggedIn': loggedIn,
        'authMethod': loggedIn ? 'claude.ai' : 'none',
        'apiProvider': 'firstParty',
        if (loggedIn) 'email': 'someone@example.com',
        if (loggedIn) 'orgId': '00000000-0000-4000-8000-000000000000',
        if (loggedIn) 'orgName': 'Example',
        if (loggedIn) 'subscriptionType': 'max',
        'configDirectory': '/home/someone/.claude',
        'loginExpiresAt': expiresAt?.toUtc().toIso8601String(),
      }),
    );

    /// Claude's login's status as the server reads it through Claude's
    /// part, its program printing [file] and ending with 1 for a login
    /// that's out, as Claude's does; closed after the group (mechanics
    /// only).
    Future<LoginStatus?> Function(
      AgentKind vendor, {
      String? file,
      String? token,
    })
    statusIn(String file) {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.claude: [
            '/bin/sh',
            '-c',
            r'cat "$0"; grep -q "\"loggedIn\": true" "$0"',
            file,
          ],
        },
      );
      addTearDown(accounts.close);
      return accounts.loginStatus;
    }

    /// Claude's logins' statuses as the server reads them through Claude's
    /// part: Main's, its program printing [main]; and [token]'s, given in
    /// its file as a launch gives it, its program printing [second]; each
    /// ending with 1 for a login that's out, as Claude's does; closed after
    /// the group or test (mechanics only).
    Future<LoginStatus?> Function(
      AgentKind vendor, {
      String? file,
      String? token,
    })
    statusesIn({
      required String main,
      required String token,
      required String second,
      required String folder,
    }) {
      final accounts = ProviderAccounts(
        logins: {
          AgentKind.claude: [
            '/bin/sh',
            '-c',
            r'cat "$0"; grep -q "\"loggedIn\": true" "$0"',
            main,
          ],
        },
        tokenLogins: {
          AgentKind.claude: (file) => [
            '/bin/sh',
            '-c',
            r'[ "$(cat "$0")" = "$1" ] || exit 2; '
                r'cat "$2"; grep -q "\"loggedIn\": true" "$2"',
            file,
            token,
            second,
          ],
        },
        credentials: CredentialFiles('$folder/token-files'),
      );
      addTearDown(accounts.close);
      return accounts.loginStatus;
    }

    group(
      'Given a Claude agent of a project at rest, kept by a server that read no login\'s status and stopped on Dec 7 at 12:00, and Claude\'s auth status saying it\'s logged out,',
      () {
        late ResumeWorld first;
        late String status;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          status = '${(await scratchFolder()).path}/status.json';
          await printsStatus(status, loggedIn: false);
          first = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
          );
          agent = await first.idleAgent('s371-start');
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
              loginStatus: statusIn(status),
            );
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
          });

          test('then "Log Claude in" waits for you in its chat.', () {
            final check = world.decisions!.decisionIn(projectId, 'login/c1');

            expect(
              (check?.question, check?.state, check?.chatId),
              ('Log Claude in', DecisionState.waiting, agent.chatId),
            );
          });
        });
      },
    );

    group(
      'Given a Grok agent of a project at rest on Dec 7 at 12:00, its login\'s file not there, and Grok\'s whoami answering as its kit recorded it logged out,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          final folder = (await scratchFolder()).path;
          final accounts = ProviderAccounts(
            logins: {
              AgentKind.grok: Player(
                Kit.named('grok'),
              ).program('login/logged_out.jsonl'),
            },
          );
          addTearDown(accounts.close);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginFiles: {AgentKind.grok: '$folder/auth.json'},
            homes: {AgentKind.grok: (await scratchFolder()).path},
            loginStatus: accounts.loginStatus,
          );
          agent = await world.idleAgent('s371-grok', kind: AgentKind.grok);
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
            'then "Log Grok in" waits for you in its chat, its agent stopped by nothing.',
            () {
              final check = world.decisions!.decisionIn(projectId, 'login/c1');

              expect(
                (
                  check?.question,
                  check?.state,
                  check?.chatId,
                  world.interruptionOf(agent.chatId),
                ),
                ('Log Grok in', DecisionState.waiting, agent.chatId, null),
              );
            },
          );
        });
      },
    );

    group(
      'Given a Claude agent of a project at rest on Dec 7 at 12:00, and Claude\'s auth status saying it\'s logged out,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          final status = '${(await scratchFolder()).path}/status.json';
          await printsStatus(status, loggedIn: false);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: statusIn(status),
          );
          agent = await world.idleAgent('s371-out');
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
            'then "Log Claude in" waits for you in its chat, its agent stopped by nothing.',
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
                  'Log Claude in',
                  DecisionState.waiting,
                  agent.chatId,
                  null,
                ),
              );
            },
          );

          group('and its turn then stops on its refused login,', () {
            setUpAll(() async {
              await world.writes(agent.path, [
                claudeApiError(
                  'auth',
                  'Please run /login · API Error: 401',
                  DateTime.utc(2026, 12, 8, 12),
                  error: 'authentication_failed',
                ),
              ]);
              await world.status(agent.agentId, 'blocked');
              await until(
                () => world.interruptionOf(agent.chatId)?.checkId != null,
                what: 'its stop holding a check',
              );
            });

            test(
              'then its stop holds that check, and no second one opens.',
              () {
                expect(
                  (
                    world.interruptionOf(agent.chatId)?.checkId,
                    world.decisions!.decisionIn(projectId, 'login/c2'),
                  ),
                  (
                    world.decisions!.decisionIn(projectId, 'login/c1')?.id,
                    null,
                  ),
                );
              },
            );
          });
        });
      },
    );

    group(
      'Given a Claude agent of a project at rest on Dec 7 at 12:00, its login\'s file written before, and Claude\'s auth status saying it\'s logged in until Dec 10 at 12:00,',
      () {
        late ResumeWorld world;
        late String status;
        late String login;
        late int projectId;

        setUpAll(() async {
          final folder = (await scratchFolder()).path;
          status = '$folder/status.json';
          login = '$folder/.credentials.json';
          await printsStatus(
            status,
            loggedIn: true,
            expiresAt: DateTime.utc(2026, 12, 10, 12),
          );
          await File(login).writeAsString('{}');
          await File(login).setLastModified(DateTime.utc(2026, 11, 10, 12));
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginFiles: {AgentKind.claude: login},
            loginStatus: statusIn(status),
          );
          final agent = await world.idleAgent('s371-ahead');
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        });

        group(
          'when the day\'s read comes on Dec 8 at 12:00, two days before,',
          () {
            setUpAll(() async {
              world.clock.moveTo(DateTime.utc(2026, 12, 8, 12));
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1') != null,
                what: 'its check',
              );
            });

            test(
              'then "Log Claude in before Dec 10" sits under Not blocking, and no other check opens.',
              () {
                final check = world.decisions!.decisionIn(
                  projectId,
                  'login/c1',
                );

                expect(
                  (
                    check?.question,
                    check?.state,
                    world.decisions!.decisionIn(projectId, 'login/c2'),
                  ),
                  (
                    'Log Claude in before Dec 10',
                    DecisionState.notBlocking,
                    null,
                  ),
                );
              },
            );

            group(
              'and you log Claude in again, its file written, its status running until Jan 7, and the clock comes to 12:00:30,',
              () {
                setUpAll(() async {
                  await printsStatus(
                    status,
                    loggedIn: true,
                    expiresAt: DateTime.utc(2027, 1, 7, 12),
                  );
                  await File(login).writeAsString('{"new": true}');
                  world.clock.moveTo(DateTime.utc(2026, 12, 8, 12, 0, 30));
                  await until(
                    () =>
                        world.decisions!
                            .decisionIn(projectId, 'login/c1')
                            ?.state ==
                        DecisionState.settled,
                    what: 'its check settled',
                  );
                });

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
      'Given a Claude agent of a project at rest on Dec 7 at 12:00, and Claude\'s auth status saying it\'s logged in until Dec 8 at 16:00, whose day\'s read on Dec 8 at 12:00 opened "Log Claude in before Dec 8",',
      () {
        late ResumeWorld world;
        late String status;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          status = '${(await scratchFolder()).path}/status.json';
          await printsStatus(
            status,
            loggedIn: true,
            expiresAt: DateTime.utc(2026, 12, 8, 16),
          );
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: statusIn(status),
          );
          agent = await world.idleAgent('s371-runs-out');
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          world.clock.moveTo(DateTime.utc(2026, 12, 8, 12));
          await until(
            () =>
                world.decisions!.decisionIn(projectId, 'login/c1')?.question ==
                'Log Claude in before Dec 8',
            what: 'its warning',
          );
        });

        group(
          'when its login runs out, its status then saying it\'s logged out, and its turn stops on its refused login at 16:01,',
          () {
            late List<String> open;

            setUpAll(() async {
              await printsStatus(status, loggedIn: false);
              final at = DateTime.utc(2026, 12, 8, 16, 1);
              world.clock.moveTo(at);
              await world.status(agent.agentId, 'working');
              await world.writes(agent.path, [
                claudeApiError(
                  'auth',
                  'Please run /login · API Error: 401',
                  at,
                  error: 'authentication_failed',
                ),
              ]);
              await world.status(agent.agentId, 'blocked');
              await until(
                () => world.interruptionOf(agent.chatId)?.checkId != null,
                what: 'its stop holding a check',
              );
              open = [
                for (final check in await world.decisions!.openServerChecks(
                  'login',
                ))
                  check.question,
              ];
            });

            test(
              'then "Log Claude in" is the login\'s one open check, its warning settled.',
              () {
                expect(
                  [
                    open,
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state,
                  ],
                  [
                    ['Log Claude in'],
                    DecisionState.settled,
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent of a project at work on claude-opus-5-5 at max effort, on Dec 7 at 12:00, and Claude\'s auth status saying it\'s logged in until Jan 5,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          final status = '${(await scratchFolder()).path}/status.json';
          await printsStatus(
            status,
            loggedIn: true,
            expiresAt: DateTime.utc(2027, 1, 5, 19, 49, 13, 255),
          );
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: statusIn(status),
          );
          agent = await world.idleAgent(
            's371-lost',
            model: 'claude-opus-5-5',
            effort: 'max',
          );
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await world.status(agent.agentId, 'working');
        });

        group(
          'when its turn stops on its refused login, hc saying it\'s blocked, as chat 38\'s did, and its new process reports in at rest,',
          () {
            late List<List<String>> runs;
            late String back;

            setUpAll(() async {
              await world.writes(agent.path, [
                claudeApiError(
                  'auth',
                  'Please run /login · API Error: 401',
                  DateTime.utc(2026, 12, 7, 12),
                  error: 'authentication_failed',
                ),
              ]);
              await world.status(agent.agentId, 'blocked');
              await until(
                () => _runsFor(world, agent.chatId).length == 2,
                what: 'its relaunch',
              );
              runs = _runsFor(world, agent.chatId);
              back = _latestTerminalOf(world, agent.chatId);
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).contains(resumeNote),
                what: 'the resume note on its new process',
              );
            });

            test(
              'then its process comes back resuming its session on claude-opus-5-5 at max effort.',
              () {
                expect(
                  runs.last,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'max',
                    '--resume',
                    's371-lost',
                  ]),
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
      'Given Second kept with its token, a Claude agent of a project at work on it on Dec 7 at 12:00, and Claude\'s auth status saying Main\'s login is in, and Second\'s token\'s, read under it, out,',
      () {
        const token = 'sk-ant-oat01-s371-second-made-up';
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) agent;
        late int projectId;

        setUpAll(() async {
          final folder = (await scratchFolder()).path;
          await printsStatus('$folder/main.json', loggedIn: true);
          await printsStatus('$folder/second.json', loggedIn: false);
          final subscriptions = await keptSubscriptions(builder);
          final second = (await subscriptions.add('Second', token)).id!;
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            subscriptions: subscriptions,
            credentials: '$folder/credentials',
            startsOn: () async => second,
            loginStatus: statusesIn(
              main: '$folder/main.json',
              token: token,
              second: '$folder/second.json',
              folder: folder,
            ),
          );
          agent = await world.idleAgent('s371-second');
          projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
          await world.status(agent.agentId, 'working');
        });

        group('when its turn stops on its refused login,', () {
          setUpAll(() async {
            await world.writes(agent.path, [
              claudeApiError(
                'auth',
                'Please run /login · API Error: 401',
                DateTime.utc(2026, 12, 7, 12),
                error: 'authentication_failed',
              ),
            ]);
            await world.status(agent.agentId, 'error');
            await until(
              () => world.interruptionOf(agent.chatId)?.checkId != null,
              what: 'its stop holding a check',
            );
          });

          test(
            'then its status, read with Second\'s token, opens "Log Claude in on Second" in its chat, and its process isn\'t restarted.',
            () {
              final check = world.decisions!.decisionIn(projectId, 'login/c1');

              expect(
                (
                  check?.question,
                  check?.state,
                  check?.chatId,
                  _runsFor(world, agent.chatId).length,
                ),
                (
                  'Log Claude in on Second',
                  DecisionState.waiting,
                  agent.chatId,
                  1,
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given two Claude agents of a project on Main on Dec 7 at 12:00, the first at work and the second at rest, and Claude\'s auth status unreadable, its program ending with 1 and printing nothing,',
      () {
        late ResumeWorld world;
        late ({String agentId, int chatId, String path}) first;
        late ({String agentId, int chatId, String path}) second;
        late int projectId;

        setUpAll(() async {
          final unread = ProviderAccounts(
            logins: {
              AgentKind.claude: ['/bin/sh', '-c', 'exit 1'],
            },
          );
          addTearDown(unread.close);
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(DateTime.utc(2026, 12, 7, 12)),
            checks: true,
            loginStatus: unread.loginStatus,
          );
          first = await world.idleAgent('s371-first');
          second = await world.idleAgent('s371-other');
          projectId = world.chats.agents.chat(first.chatId)!.projectId!;
          await world.status(first.agentId, 'working');
        });

        group(
          'when the first one\'s turn stops on its refused login, hc saying it\'s blocked, its check opened, and the second one\'s turn gets through at 12:05,',
          () {
            late List<List<String>> runs;
            late String back;

            setUpAll(() async {
              await world.writes(first.path, [
                claudeApiError(
                  'auth',
                  'Please run /login · API Error: 401',
                  DateTime.utc(2026, 12, 7, 12),
                  error: 'authentication_failed',
                ),
              ]);
              await world.status(first.agentId, 'blocked');
              await until(
                () => world.interruptionOf(first.chatId)?.checkId != null,
                what: 'its stop holding a check',
              );
              final at = DateTime.utc(2026, 12, 7, 12, 5);
              world.clock.moveTo(at);
              await world.status(second.agentId, 'working');
              await world.writes(second.path, [
                claudeReply('other-r1', 'Done.', at, tokens: 2),
                claudeTurnEnd('other-end', at),
              ]);
              await world.status(second.agentId, 'idle');
              await world.readThrough(second.chatId, second.path);
              await until(
                () => _runsFor(world, first.chatId).length == 2,
                what: 'its relaunch',
              );
              runs = _runsFor(world, first.chatId);
              back = _latestTerminalOf(world, first.chatId);
              await world.status(back, 'idle');
              await until(
                () => world.typedInto(back).contains(resumeNote),
                what: 'the resume note on its new process',
              );
            });

            test(
              'then the first one\'s process comes back resuming its session.',
              () {
                expect(
                  runs.last,
                  containsAllInOrder(['--resume', 's371-first']),
                );
              },
            );

            test(
              'then "Continue where you stopped." goes into its new process alone.',
              () {
                expect(
                  [world.typedInto(back), world.typedInto(first.agentId)],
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

    group(
      'Given Second kept with its token, a Claude agent of a project at rest on Main and another at rest on Second, on Dec 7 at 12:00, and Claude\'s auth status saying Main\'s login is in and Second\'s token\'s out,',
      () {
        const token = 'sk-ant-oat01-s371-second-made-up';
        final at = DateTime.utc(2026, 12, 7, 12);
        late ResumeWorld world;
        late Subscriptions subscriptions;
        late int second;
        late ({String agentId, int chatId, String path}) onMain;
        late ({String agentId, int chatId, String path}) onSecond;

        setUp(() async {
          final folder = (await scratchFolder()).path;
          await printsStatus('$folder/main.json', loggedIn: true);
          await printsStatus('$folder/second.json', loggedIn: false);
          subscriptions = await keptSubscriptions(builder);
          second = (await subscriptions.add('Second', token)).id!;
          int? startsOn;
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            checks: true,
            subscriptions: subscriptions,
            credentials: '$folder/credentials',
            startsOn: () async => startsOn,
            loginStatus: statusesIn(
              main: '$folder/main.json',
              token: token,
              second: '$folder/second.json',
              folder: folder,
            ),
          );
          onMain = await world.idleAgent('s371-on-main');
          startsOn = second;
          onSecond = await world.idleAgent('s371-on-second');
        });

        /// Has the agent on Main take a turn that gets through at [when]
        /// (mechanics only).
        Future<void> mainGetsThrough(DateTime when) async {
          await world.status(onMain.agentId, 'working');
          await world.writes(onMain.path, [
            claudeReply('main-r1', 'Done.', when, tokens: 2),
            claudeTurnEnd('main-end', when),
          ]);
          await world.status(onMain.agentId, 'idle');
          await world.readThrough(onMain.chatId, onMain.path);
        }

        test(
          'when the agent on Main gets through, and the day\'s read comes on Dec 8 at 12:00, '
          'then "Log Claude in on Second" waits for you in the chat on Second, and no other check opens.',
          () async {
            await mainGetsThrough(at);
            world.clock.moveTo(at.add(const Duration(days: 1)));
            await until(
              () => world.clock.waiting.contains(
                at.add(const Duration(days: 2)),
              ),
              what: 'the day\'s reads done',
            );

            final checks = await world.decisions!.openServerChecks('login');
            expect(
              [for (final check in checks) (check.chatId, check.question)],
              [(onSecond.chatId, 'Log Claude in on Second')],
            );
          },
        );

        test(
          'when the agent on Second stops on its refused login, and the agent on Main then gets through at 12:05, '
          'then Second\'s check still waits for you, and the agent on Second still waits on it.',
          () async {
            await world.status(onSecond.agentId, 'working');
            await world.writes(onSecond.path, [
              claudeApiError(
                'second-auth',
                'Please run /login · API Error: 401',
                at,
                error: 'authentication_failed',
              ),
            ]);
            await world.status(onSecond.agentId, 'blocked');
            await until(
              () => world.interruptionOf(onSecond.chatId)?.checkId != null,
              what: 'the agent on Second waiting on its check',
            );
            final when = at.add(const Duration(minutes: 5));
            world.clock.moveTo(when);
            await mainGetsThrough(when);
            await world.resume.close();

            final project = world.chats.agents
                .chat(onSecond.chatId)!
                .projectId!;
            final check = world.decisions!.decisionIn(project, 'login/c1');
            expect(
              (
                check?.question,
                check?.state,
                world.interruptionOf(onSecond.chatId)?.checkId,
              ),
              ('Log Claude in on Second', DecisionState.waiting, check?.id),
            );
          },
        );

        test(
          'when the agent on Second stops on its refused login, you remove Second in Providers while its process still runs, and the agent on Main then gets through at 12:05, '
          'then Second\'s check still waits for you, its process still on Second (the coordinator\'s ruling on S371\'s round 3).',
          () async {
            await world.status(onSecond.agentId, 'working');
            await world.writes(onSecond.path, [
              claudeApiError(
                'second-auth',
                'Please run /login · API Error: 401',
                at,
                error: 'authentication_failed',
              ),
            ]);
            await world.status(onSecond.agentId, 'blocked');
            await until(
              () => world.interruptionOf(onSecond.chatId)?.checkId != null,
              what: 'the agent on Second waiting on its check',
            );
            await subscriptions.remove(second);
            final when = at.add(const Duration(minutes: 5));
            world.clock.moveTo(when);
            await mainGetsThrough(when);
            await world.resume.close();

            final checks = await world.decisions!.openServerChecks('login');
            expect(
              [
                world.chats.agents.subscriptionRunning(onSecond.chatId),
                for (final check in checks) check.question,
              ],
              [second, 'Log Claude in on Second'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// The command lines [world]'s hc was asked to run for chat [chatId], in
/// order (mechanics only).
List<List<String>> _runsFor(ResumeWorld world, int chatId) => [
  for (final (method, params) in world.chats.core.calls)
    if (method == 'terminal.run' &&
        (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
      (params['argv']! as List).cast<String>(),
];

/// The terminal [world]'s hc made for chat [chatId]'s latest run
/// (mechanics only).
String _latestTerminalOf(ResumeWorld world, int chatId) => world
    .chats
    .terminals
    .records
    .entries
    .lastWhere(
      (entry) => (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
    )
    .key;
