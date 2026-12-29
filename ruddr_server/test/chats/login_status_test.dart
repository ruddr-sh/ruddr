import 'dart:async';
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
    /// part: Main's, its program printing [main]; and each token's of
    /// [tokens], given in its file as a launch gives it, its program
    /// printing the file [tokens] names for it, and failing for another
    /// token; each ending with 1 for a login that's out, as Claude's does.
    /// Each token's read, once it answered, adds that token to [answered],
    /// when given. Closed after the group or test (mechanics only).
    Future<LoginStatus?> Function(
      AgentKind vendor, {
      String? file,
      String? token,
    })
    statusesIn({
      required String main,
      required Map<String, String> tokens,
      required String folder,
      List<String>? answered,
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
            r'given="$(cat "$0")"; '
                r'while [ $# -gt 1 ]; do '
                r'if [ "$given" = "$1" ]; then '
                r'cat "$2"; grep -q "\"loggedIn\": true" "$2"; exit; fi; '
                r'shift 2; done; exit 2',
            file,
            for (final MapEntry(key: token, value: printed)
                in tokens.entries) ...[token, printed],
          ],
        },
        credentials: CredentialFiles('$folder/token-files'),
      );
      addTearDown(accounts.close);
      return (vendor, {file, token}) async {
        final status = await accounts.loginStatus(
          vendor,
          file: file,
          token: token,
        );
        if (token != null) answered?.add(token);
        return status;
      };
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
          late List<String?> says;

          setUpAll(() async {
            world.clock.moveTo(DateTime.utc(2026, 12, 8, 12));
            await until(
              () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
              what: 'its check',
            );
            final check = world.decisions!.decisionIn(projectId, 'login/c1')!;
            final version = (await untilDone(
              world.decisions!.get(check.id!).first,
              'its check\'s words',
            )).version!;
            says = [for (final block in version.blocks) block.text];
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

          test(
            'then its check says that each agent it stopped resumes where it stopped.',
            () {
              expect(says, [
                'Log Claude in',
                'Claude\'s login is out, and Ruddr can\'t log in for you. '
                    'Run `claude` in a terminal and type `/login`. '
                    'Once it works again, each agent it stopped resumes where it stopped, '
                    'and this check settles itself.',
              ]);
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

            test(
              'then its check gives the time its login ends, beside the day it names (S846).',
              () {
                final day = world.decisions!
                    .decisionIn(projectId, 'login/c1')
                    ?.day;

                expect(
                  (day?.said, day?.at.toUtc()),
                  ('Dec 10', DateTime.utc(2026, 12, 10, 12)),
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
              tokens: {token: '$folder/second.json'},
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
              await until(
                () =>
                    world.decisions!.decisionIn(projectId, 'login/c1')?.state ==
                    DecisionState.settled,
                what: 'its check settled',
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
              tokens: {token: '$folder/second.json'},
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

    group(
      'Given Second kept with a token Claude\'s auth status reads out, a Claude agent of a project at work on it on Dec 7 at 12:00 whose turn stopped on its refused login, its check waiting for you, and Second then removed in Providers while its process still runs,',
      () {
        const refused = 'sk-ant-oat01-s391-refused-made-up';
        const renewed = 'sk-ant-oat01-s391-renewed-made-up';
        final at = DateTime.utc(2026, 12, 7, 12);
        late String folder;
        late ResumeWorld world;
        late Subscriptions subscriptions;
        late int second;
        late ({String agentId, int chatId, String path}) agent;
        late int checkId;
        late List<String> answered;

        setUp(() async {
          folder = (await scratchFolder()).path;
          answered = [];
          await printsStatus('$folder/main.json', loggedIn: true);
          await printsStatus('$folder/refused.json', loggedIn: false);
          subscriptions = await keptSubscriptions(builder);
          second = (await subscriptions.add('Second', refused)).id!;
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            checks: true,
            subscriptions: subscriptions,
            credentials: '$folder/credentials',
            startsOn: () async => second,
            loginStatus: statusesIn(
              main: '$folder/main.json',
              tokens: {
                refused: '$folder/refused.json',
                renewed: '$folder/renewed.json',
              },
              folder: folder,
              answered: answered,
            ),
          );
          agent = await world.idleAgent('s391-second');
          await world.status(agent.agentId, 'working');
          await world.writes(agent.path, [
            claudeApiError(
              'second-auth',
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
          checkId = world.interruptionOf(agent.chatId)!.checkId!;
          await subscriptions.remove(second);
        });

        group(
          'when you add Second again at 12:05 with another token, which Claude\'s auth status reads in,',
          () {
            late int again;

            setUp(() async {
              await printsStatus('$folder/renewed.json', loggedIn: true);
              world.clock.moveTo(at.add(const Duration(minutes: 5)));
              again = (await subscriptions.add('Second', renewed)).id!;
              await until(
                () => _runsFor(world, agent.chatId).length == 2,
                what: 'its relaunch',
              );
              await until(
                () =>
                    world.decisions!.rowOf(checkId)?.state ==
                    DecisionState.settled,
                what: 'its check settled',
              );
            });

            test(
              'then its agent comes back on a new process on the new Second, resuming its session.',
              () {
                expect(
                  [
                    _subscriptionsOf(world, agent.chatId),
                    _runsFor(world, agent.chatId).last,
                  ],
                  [
                    ['$second', '$again'],
                    containsAllInOrder(['--resume', 's391-second']),
                  ],
                );
              },
            );

            test('then its check is settled.', () {
              expect(
                world.decisions!.rowOf(checkId)?.state,
                DecisionState.settled,
              );
            });
          },
        );

        test(
          'when you add Second again at 12:05 with another token, which Claude\'s auth status reads in, while hc is still stopping its old process, '
          'then its check still waits for you, its agent not launched again yet (S391).',
          () async {
            await printsStatus('$folder/renewed.json', loggedIn: true);
            final killAsked = Completer<void>();
            final killed = Completer<void>();
            addTearDown(() {
              if (!killed.isCompleted) killed.complete();
            });
            final answer = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) {
              if (method != 'terminal.kill' ||
                  params['terminal'] != agent.agentId) {
                return answer(method, params);
              }
              if (!killAsked.isCompleted) killAsked.complete();
              return killed.future.then((_) => answer(method, params));
            };
            world.clock.moveTo(at.add(const Duration(minutes: 5)));
            await subscriptions.add('Second', renewed);
            await killAsked.future;
            // Its try went in, and what it does by then is done, once the
            // server's close waits for it.
            await world.resume.close();

            expect(
              [
                world.decisions!.rowOf(checkId)?.state,
                _subscriptionsOf(world, agent.chatId),
              ],
              [
                DecisionState.waiting,
                ['$second'],
              ],
            );
          },
        );

        test(
          'when you add Second again at 12:05 with another token, which Claude\'s auth status reads out too, and an agent started after that read then stops on Claude at capacity, '
          'then its check still waits for you, and its agent still waits on it on its process.',
          () async {
            await printsStatus('$folder/renewed.json', loggedIn: false);
            final when = at.add(const Duration(minutes: 5));
            world.clock.moveTo(when);
            await subscriptions.add('Second', renewed);
            await until(
              () => answered.contains(renewed),
              what: 'the new token\'s status read answered',
            );
            // The server takes what its read says, then this stop, in the
            // order they came: once the stop is kept, the read was acted on.
            final later = await world.idleAgent('s391-later');
            await world.status(later.agentId, 'working');
            await world.writes(later.path, [
              claudeApiError(
                'later-capacity',
                'API Error: 529 Overloaded. The API is at capacity',
                when,
                error: 'server_error',
              ),
            ]);
            await world.status(later.agentId, 'error');
            await until(
              () =>
                  world.interruptionOf(later.chatId)?.cause ==
                  InterruptionCause.capacity,
              what: 'the later agent\'s stop kept',
            );
            await world.resume.close();

            final check = world.decisions!.rowOf(checkId);
            expect(
              (
                check?.question,
                check?.state,
                world.interruptionOf(agent.chatId)?.checkId,
                _runsFor(world, agent.chatId).length,
              ),
              ('Log Claude in on Second', DecisionState.waiting, checkId, 1),
            );
          },
        );
      },
    );

    group(
      'Given Second kept with a token Claude\'s auth status reads out, two Claude agents of a project at work on it on Dec 7 at 12:00, each stopped on its refused login, their check waiting for you, and Second then removed in Providers while their processes still run,',
      () {
        const refused = 'sk-ant-oat01-s391-two-refused-made-up';
        const renewed = 'sk-ant-oat01-s391-two-renewed-made-up';
        final at = DateTime.utc(2026, 12, 7, 12);
        late ResumeWorld world;
        late Subscriptions subscriptions;
        late int second;
        late List<({String agentId, int chatId, String path})> agents;
        late int checkId;

        setUpAll(() async {
          final folder = (await scratchFolder()).path;
          await printsStatus('$folder/main.json', loggedIn: true);
          await printsStatus('$folder/refused.json', loggedIn: false);
          await printsStatus('$folder/renewed.json', loggedIn: true);
          subscriptions = await keptSubscriptions(builder);
          second = (await subscriptions.add('Second', refused)).id!;
          world = await ResumeWorld.start(
            builder,
            clock: FakeClock(at),
            checks: true,
            subscriptions: subscriptions,
            credentials: '$folder/credentials',
            startsOn: () async => second,
            loginStatus: statusesIn(
              main: '$folder/main.json',
              tokens: {
                refused: '$folder/refused.json',
                renewed: '$folder/renewed.json',
              },
              folder: folder,
            ),
          );
          agents = [
            await world.idleAgent('s391-two-first'),
            await world.idleAgent('s391-two-last'),
          ];
          for (final (place, agent) in agents.indexed) {
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudeApiError(
                'two-auth-$place',
                'Please run /login · API Error: 401',
                at,
                error: 'authentication_failed',
              ),
            ]);
            await world.status(agent.agentId, 'blocked');
            await until(
              () =>
                  world.interruptionOf(agent.chatId)?.cause ==
                  InterruptionCause.login,
              what: 'its stop on its login',
            );
          }
          checkId = world.interruptionOf(agents.first.chatId)!.checkId!;
          await subscriptions.remove(second);
        });

        group(
          'when you add Second again at 12:05 with another token, which Claude\'s auth status reads in, and one of them comes back on it,',
          () {
            late int again;

            setUpAll(() async {
              world.clock.moveTo(at.add(const Duration(minutes: 5)));
              again = (await subscriptions.add('Second', renewed)).id!;
              await until(
                () => agents.any(
                  (agent) => _runsFor(world, agent.chatId).length == 2,
                ),
                what: 'the first one\'s relaunch',
              );
            });

            test(
              'then their check still waits for you, the other still on its process on the old Second.',
              () {
                expect(
                  [
                    world.decisions!.rowOf(checkId)?.state,
                    [
                      for (final agent in agents)
                        ..._subscriptionsOf(world, agent.chatId),
                    ]..sort(),
                  ],
                  [
                    DecisionState.waiting,
                    ['$second', '$second', '$again']..sort(),
                  ],
                );
              },
            );

            group(
              'and at 12:06, its minute later, the other comes back on it too,',
              () {
                setUpAll(() async {
                  world.clock.moveTo(at.add(const Duration(minutes: 6)));
                  await until(
                    () => agents.every(
                      (agent) => _runsFor(world, agent.chatId).length == 2,
                    ),
                    what: 'the other one\'s relaunch',
                  );
                  await until(
                    () =>
                        world.decisions!.rowOf(checkId)?.state ==
                        DecisionState.settled,
                    what: 'their check settled',
                  );
                });

                test('then their check is settled.', () {
                  expect(
                    world.decisions!.rowOf(checkId)?.state,
                    DecisionState.settled,
                  );
                });
              },
            );
          },
        );
      },
    );

    test(
      'Given Second kept with a token Claude\'s auth status reads out, a Claude agent of a project at work on it on Dec 7 at 12:00 stopped on its refused login, its check waiting for you, another at work on it still in its turn, and Second then removed in Providers while their processes still run, '
      'when you add Second again at 12:05 with another token, which Claude\'s auth status reads out too, and the other\'s turn then gets through on its old process, '
      'then the stopped one\'s check still waits for you, its agent still waiting on it, as a turn on the old token says nothing of the new one\'s.',
      () async {
        const refused = 'sk-ant-oat01-s391-old-refused-made-up';
        const renewed = 'sk-ant-oat01-s391-old-renewed-made-up';
        final at = DateTime.utc(2026, 12, 7, 12);
        final folder = (await scratchFolder()).path;
        final answered = <String>[];
        await printsStatus('$folder/main.json', loggedIn: true);
        await printsStatus('$folder/refused.json', loggedIn: false);
        await printsStatus('$folder/renewed.json', loggedIn: false);
        final subscriptions = await keptSubscriptions(builder);
        final second = (await subscriptions.add('Second', refused)).id!;
        final world = await ResumeWorld.start(
          builder,
          clock: FakeClock(at),
          checks: true,
          subscriptions: subscriptions,
          credentials: '$folder/credentials',
          startsOn: () async => second,
          loginStatus: statusesIn(
            main: '$folder/main.json',
            tokens: {
              refused: '$folder/refused.json',
              renewed: '$folder/renewed.json',
            },
            folder: folder,
            answered: answered,
          ),
        );
        final stopped = await world.idleAgent('s391-old-stopped');
        final other = await world.idleAgent('s391-old-other');
        await world.status(other.agentId, 'working');
        await world.status(stopped.agentId, 'working');
        await world.writes(stopped.path, [
          claudeApiError(
            'old-auth',
            'Please run /login · API Error: 401',
            at,
            error: 'authentication_failed',
          ),
        ]);
        await world.status(stopped.agentId, 'blocked');
        await until(
          () => world.interruptionOf(stopped.chatId)?.checkId != null,
          what: 'its stop holding a check',
        );
        final checkId = world.interruptionOf(stopped.chatId)!.checkId!;
        await subscriptions.remove(second);
        final turnEnd = at.add(const Duration(minutes: 5));
        world.clock.moveTo(turnEnd);
        await subscriptions.add('Second', renewed);
        await until(
          () => answered.contains(renewed),
          what: 'the new token\'s status read answered',
        );
        await world.writes(other.path, [
          claudeReply('old-r1', 'Done.', turnEnd, tokens: 2),
          claudeTurnEnd('old-end', turnEnd),
        ]);
        await world.status(other.agentId, 'idle');
        await world.readThrough(other.chatId, other.path);
        await world.resume.close();

        expect(
          (
            world.decisions!.rowOf(checkId)?.state,
            world.interruptionOf(stopped.chatId)?.checkId,
            _runsFor(world, stopped.chatId).length,
          ),
          (DecisionState.waiting, checkId, 1),
        );
      },
    );

    test(
      'Given Second kept with a token Claude\'s auth status reads out, a Claude agent of a project at rest on it on Dec 7 at 12:00, and the day\'s read on Dec 8 at 12:00 having opened "Log Claude in on Second", '
      'when you remove Second, and add "second" with a token Claude\'s auth status reads in until Dec 9 at 12:00, '
      'then "Log Claude in on Second" is settled, the same subscription\'s whatever its letters\' case.',
      () async {
        const refused = 'sk-ant-oat01-s391-case-refused-made-up';
        const renewed = 'sk-ant-oat01-s391-case-renewed-made-up';
        final at = DateTime.utc(2026, 12, 7, 12);
        final folder = (await scratchFolder()).path;
        await printsStatus('$folder/main.json', loggedIn: true);
        await printsStatus('$folder/refused.json', loggedIn: false);
        await printsStatus(
          '$folder/renewed.json',
          loggedIn: true,
          expiresAt: DateTime.utc(2026, 12, 9, 12),
        );
        final subscriptions = await keptSubscriptions(builder);
        final second = (await subscriptions.add('Second', refused)).id!;
        final world = await ResumeWorld.start(
          builder,
          clock: FakeClock(at),
          checks: true,
          subscriptions: subscriptions,
          credentials: '$folder/credentials',
          startsOn: () async => second,
          loginStatus: statusesIn(
            main: '$folder/main.json',
            tokens: {
              refused: '$folder/refused.json',
              renewed: '$folder/renewed.json',
            },
            folder: folder,
          ),
        );
        final agent = await world.idleAgent('s391-case');
        final projectId = world.chats.agents.chat(agent.chatId)!.projectId!;
        world.clock.moveTo(at.add(const Duration(days: 1)));
        await until(
          () => world.decisions!.decisionIn(projectId, 'login/c1') != null,
          what: 'the day\'s check for Second',
        );
        final checkId = world.decisions!.decisionIn(projectId, 'login/c1')!.id!;
        await subscriptions.remove(second);
        await subscriptions.add('second', renewed);
        // Its read is done once its warning of Dec 9 opens.
        await until(
          () =>
              world.decisions!.decisionIn(projectId, 'login/c2')?.question ==
              'Log Claude in on second before Dec 9',
          what: 'the new token\'s read done',
        );

        expect(
          (
            world.decisions!.rowOf(checkId)?.question,
            world.decisions!.rowOf(checkId)?.state,
          ),
          ('Log Claude in on Second', DecisionState.settled),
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

/// The subscription each command line [world]'s hc was asked to run for
/// chat [chatId] is labelled with, in order, null for Main (mechanics
/// only).
List<String?> _subscriptionsOf(ResumeWorld world, int chatId) => [
  for (final (method, params) in world.chats.core.calls)
    if (method == 'terminal.run' &&
        (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
      (params['labels']! as Map)['ruddr.subscription'] as String?,
];
