import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../team/support/team_support.dart' show failureOf, teamRoles;
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';

/// What can be checked of a move to another agent is checked before the
/// first one stops (S738; other-agents.md, *A move that fails*), for each of
/// the four agents as the one picked: signed in, installed, and with a week
/// left. A move refused so changes nothing but your message, back in its
/// box saying why. Each agent's login reads as its kit recorded it.
void main() {
  const secondToken = 'sk-ant-oat01-second-made-up';
  const secondLogin = '/srv/ruddr/logins/second/auth.json';

  withServerpod(
    'A move to an agent that can\'t take the chat',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// A new world with [kind] in a chat, idle after a turn on [session],
      /// and [next] picked to take it over (mechanics only).
      Future<(PauseWorld, AgentView)> picked(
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
        await world.agents.pickAgent(first.chatId, NextAgent(agentKind: next));
        return (world, first);
      }

      /// Has [world]'s server read [kind]'s login as its kit's [recording]
      /// plays its program (mechanics only).
      void loginReads(PauseWorld world, AgentKind kind, String recording) {
        final accounts = ProviderAccounts(
          logins: {kind: Player(Kit.named(kind.name)).program(recording)},
        );
        addTearDown(accounts.close);
        world.agents.loginStatus = accounts.loginStatus;
      }

      /// Has [world]'s server read [accounts]' windows (mechanics only).
      Future<void> accountsRead(
        PauseWorld world,
        GivenAccounts accounts,
      ) async {
        final machine = await MachineWorld.start(accounts: accounts);
        await machine.machine.readProviders();
        world.agents.rooms = machine.machine;
      }

      /// A new world where Grok has Second besides Main, its week [used] per
      /// cent used until [back], and what reads it as used by another share
      /// (mechanics only).
      Future<(PauseWorld, Future<void> Function(double used))> grokOnSecond({
        required double used,
        required DateTime back,
      }) async {
        final resetsAt = back.toUtc();
        final subscriptions = await keptSubscriptions(builder);
        await subscriptions.addLogin(AgentKind.grok, 'Second', secondLogin);
        final world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          subscriptions: subscriptions,
          credentials: '${(await scratchFolder()).path}/credentials',
        );
        final accounts = GivenAccounts(
          grok: [weekWindow(used: 10, resetsAt: resetsAt)],
        );
        final machine = await MachineWorld.start(
          subscriptions: subscriptions,
          accounts: accounts,
        );
        Future<void> reads(double used) async {
          accounts.logins[secondLogin] = [
            weekWindow(used: used, resetsAt: resetsAt),
          ];
          await machine.machine.readProviders();
        }

        await reads(used);
        world.agents.rooms = machine.machine;
        return (world, reads);
      }

      /// Your message [text] waits for [agent]'s answer, a question of its
      /// own, and is Not sent, as its process ends (mechanics only).
      Future<void> leftNotSent(
        PauseWorld world,
        AgentView agent,
        String text,
      ) async {
        world.terminals.status(agent.id, 'blocked', kind: 'question');
        await world.agents.until(
          agent.chatId,
          (record) => record.liveTerminal?.blockedOnYou ?? false,
          timeout: hangAfter,
        );
        await world.agents.sendToChat(agent.chatId, text);
        world.terminals.exit(agent.id, exitCode: 1);
        await until(
          () => world.agents
              .heldOf(agent.chatId)
              .any((item) => item.notSent != null),
          what: 'your message Not sent',
        );
      }

      /// Whose chat [first]'s is, whom its card says takes it next, how
      /// often anything ran in it, and what was done to its agent beside
      /// typing (mechanics only).
      List<Object?> standsAs(PauseWorld world, AgentView first) {
        final row = world.list.rowOf(first.chatId)!;
        return [
          row.agentKind,
          row.nextAgent?.agentKind,
          world.runsOf(first.chatId).length,
          world.callsTo(first.id).contains('terminal.kill'),
          world.typedInto(first.id),
        ];
      }

      group(
        'Given Codex idle after a turn on session "s738-out1", with Claude picked to take it over, whose login its program reads as out,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's738-out1',
            );
            loginReads(world, AgentKind.claude, 'login/logged_out.jsonl');
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Claude Code isn\'t signed in here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Claude Code isn\'t signed in here',
                );
              },
            );

            test(
              'then the chat is Codex\'s, neither stopped nor typed it, and its card still names Claude to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.codex,
                  AgentKind.claude,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Codex idle after a turn on session "s738-gone1", with Claude picked to take it over, whose program is gone from this machine,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's738-gone1',
            );
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.claude ? null : '2.1.330';
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Claude Code isn\'t installed here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Claude Code isn\'t installed here',
                );
              },
            );

            test(
              'then the chat is Codex\'s, neither stopped nor typed it, and its card still names Claude to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.codex,
                  AgentKind.claude,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Codex idle after a turn on session "s738-spent1", with Claude picked to take it over, whose week is spent until 14:00 on 27 December 2099,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.codex,
              AgentKind.claude,
              session: 's738-spent1',
            );
            await accountsRead(
              world,
              GivenAccounts(
                claude: [
                  weekWindow(
                    used: 100,
                    resetsAt: DateTime(2099, 12, 27, 14).toUtc(),
                  ),
                ],
              ),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Claude has no week left until 14:00 on 27 December.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Claude has no week left until 14:00 on 27 December',
                );
              },
            );

            test(
              'then the chat is Codex\'s, neither stopped nor typed it, and its card still names Claude to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.codex,
                  AgentKind.claude,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-out2", with Codex picked to take it over, whose login its program reads as out,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-out2',
            );
            loginReads(world, AgentKind.codex, 'login/logged_out.jsonl');
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Codex isn\'t signed in here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Codex isn\'t signed in here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Codex to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.codex,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-gone2", with Codex picked to take it over, whose program is gone from this machine,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-gone2',
            );
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.codex ? null : '2.1.330';
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Codex isn\'t installed here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Codex isn\'t installed here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Codex to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.codex,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-spent2", with Codex picked to take it over, whose week is spent until 14:00 on 27 December 2099,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-spent2',
            );
            await accountsRead(
              world,
              GivenAccounts(
                codex: [
                  weekWindow(
                    used: 100,
                    resetsAt: DateTime(2099, 12, 27, 14).toUtc(),
                  ),
                ],
              ),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Codex has no week left until 14:00 on 27 December.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Codex has no week left until 14:00 on 27 December',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Codex to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.codex,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-out3", with Grok picked to take it over, whose login its program reads as out,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.grok,
              session: 's738-out3',
            );
            loginReads(world, AgentKind.grok, 'login/logged_out.jsonl');
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Grok Build isn\'t signed in here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Grok Build isn\'t signed in here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Grok to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.grok,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-gone3", with Grok picked to take it over, whose program is gone from this machine,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.grok,
              session: 's738-gone3',
            );
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.grok ? null : '2.1.330';
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Grok Build isn\'t installed here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Grok Build isn\'t installed here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Grok to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.grok,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-spent3", with Grok picked to take it over, whose month is spent until 14:00 on 27 December 2099,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.grok,
              session: 's738-spent3',
            );
            await accountsRead(
              world,
              GivenAccounts(
                grok: [
                  monthWindow(
                    used: 100,
                    resetsAt: DateTime(2099, 12, 27, 14).toUtc(),
                  ),
                ],
              ),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Grok has no month left until 14:00 on 27 December.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Grok has no month left until 14:00 on 27 December',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Grok to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.grok,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-out4", with Antigravity picked to take it over, whose login its program reads as out,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.antigravity,
              session: 's738-out4',
            );
            loginReads(world, AgentKind.antigravity, 'usage/logged_out.jsonl');
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Antigravity CLI isn\'t signed in here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Antigravity CLI isn\'t signed in here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Antigravity to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.antigravity,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-gone4", with Antigravity picked to take it over, whose program is gone from this machine,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.antigravity,
              session: 's738-gone4',
            );
            world.agents.installedVersion = (kind) =>
                kind == AgentKind.antigravity ? null : '2.1.330';
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Antigravity CLI isn\'t installed here.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Antigravity CLI isn\'t installed here',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Antigravity to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.antigravity,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-spent4", with Antigravity picked to take it over, whose week is spent until 14:00 on 27 December 2099,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            (world, first) = await picked(
              AgentKind.claude,
              AgentKind.antigravity,
              session: 's738-spent4',
            );
            await accountsRead(
              world,
              GivenAccounts(
                antigravity: [
                  weekWindow(
                    used: 100,
                    resetsAt: DateTime(2099, 12, 27, 14).toUtc(),
                  ),
                ],
              ),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Antigravity has no week left until 14:00 on 27 December.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Antigravity has no week left until 14:00 on 27 December',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Antigravity to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.antigravity,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Codex idle after a turn on session "s738-second1", with Claude picked to take it over on Second, whose token reads as signed out, while Main is signed in,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', secondToken);
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            world.agents.loginStatus = (kind, {file, token}) async =>
                LoginStatus(loggedIn: token != secondToken);
            first = await idleIn(
              world,
              AgentKind.codex,
              session: 's738-second1',
            );
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.claude, subscription: 'Second'),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Claude Code isn\'t signed in on Second.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Claude Code isn\'t signed in on Second',
                );
              },
            );

            test(
              'then the chat is Codex\'s, neither stopped nor typed it, and its card still names Claude to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.codex,
                  AgentKind.claude,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-second2", with Grok picked to take it over on Second, whose login file reads as signed out, while Main is signed in,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', secondLogin);
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(handoverModels),
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            world.agents.loginStatus = (kind, {file, token}) async =>
                LoginStatus(loggedIn: file != secondLogin);
            first = await idleIn(
              world,
              AgentKind.claude,
              session: 's738-second2',
            );
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.grok, subscription: 'Second'),
            );
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Grok Build isn\'t signed in on Second.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Grok Build isn\'t signed in on Second',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Grok to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.grok,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-second3", with Grok picked to take it over on Second, whose week is spent since, until 14:00 on 27 December 2099, while Main\'s has room,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            final Future<void> Function(double used) secondReads;
            (world, secondReads) = await grokOnSecond(
              used: 40,
              back: DateTime(2099, 12, 27, 14),
            );
            first = await idleIn(
              world,
              AgentKind.claude,
              session: 's738-second3',
            );
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.grok, subscription: 'Second'),
            );
            await secondReads(100);
          });

          group('when your message "Look again." goes,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.agents.sendToChat(first.chatId, 'Look again.'),
              );
            });

            test(
              'then it is back in its box, saying Second has no week left until 14:00 on 27 December.',
              () {
                expect(
                  (failure as AgentException?)?.message,
                  'Second has no week left until 14:00 on 27 December',
                );
              },
            );

            test(
              'then the chat is Claude\'s, neither stopped nor typed it, and its card still names Grok to take it over.',
              () {
                expect(standsAs(world, first), [
                  AgentKind.claude,
                  AgentKind.grok,
                  1,
                  false,
                  isEmpty,
                ]);
              },
            );
          });

          group(
            'when your message "Look again." goes, and the app that lost its answer asks what became of it,',
            () {
              late SendFate fate;

              setUpAll(() async {
                await failureOf(
                  () => world.agents.sendToChat(
                    first.chatId,
                    'Look again.',
                    sendId: 's846-lost',
                  ),
                );
                fate = await world.agents.sendOnce.fateOf('s846-lost');
              });

              test(
                'then it was refused, as Second has no week left until 14:00 on 27 December.',
                () {
                  expect(
                    [fate.kind, fate.reason],
                    [
                      SendFateKind.refused,
                      'Second has no week left until 14:00 on 27 December.',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Claude ended on session "s846-again", your message "Look again." Not sent in its chat, and Grok picked to take the chat over on Second, whose week is spent since, until 14:00 on 27 December 2099, while Main\'s has room,',
        () {
          late PauseWorld world;
          late AgentView first;

          setUpAll(() async {
            final Future<void> Function(double used) secondReads;
            (world, secondReads) = await grokOnSecond(
              used: 40,
              back: DateTime(2099, 12, 27, 14),
            );
            first = await idleIn(
              world,
              AgentKind.claude,
              session: 's846-again',
            );
            await leftNotSent(world, first, 'Look again.');
            await world.agents.pickAgent(
              first.chatId,
              NextAgent(agentKind: AgentKind.grok, subscription: 'Second'),
            );
            await secondReads(100);
          });

          group('when you send your message again,', () {
            late List<(String?, String?)> shown;

            setUpAll(() async {
              await failureOf(
                () => world.agents.sendAgain(
                  first.chatId,
                  world.agents.heldOf(first.chatId).single.id,
                ),
              );
              shown = [
                for (final item in world.agents.heldOf(first.chatId))
                  (item.text, item.notSent),
              ];
            });

            test(
              'then it is Not sent still, as Second has no week left until 14:00 on 27 December.',
              () {
                expect(shown, [
                  (
                    'Look again.',
                    'Second has no week left until 14:00 on 27 December.',
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-five", with Codex picked to take it over, its week with room and its five hours spent,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (world, claude) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-five',
            );
            await accountsRead(
              world,
              GivenAccounts(
                codex: [
                  weekWindow(
                    used: 40,
                    resetsAt: DateTime(2099, 12, 27, 14).toUtc(),
                  ),
                  fiveHoursWindow(
                    used: 100,
                    resetsAt: DateTime(2099, 12, 24, 14).toUtc(),
                  ),
                ],
              ),
            );
          });

          group('when your message "Look again." goes,', () {
            setUpAll(() async {
              await world.agents.sendToChat(claude.chatId, 'Look again.');
              await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's738-five-codex',
                path: await newTranscript('s738-five-codex'),
              );
            });

            test('then the chat is Codex\'s, as a new chat of it is.', () {
              expect(
                world.list.rowOf(claude.chatId)?.agentKind,
                AgentKind.codex,
              );
            });
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-unread", with Codex picked to take it over, whose program fails as its login is read,',
        () {
          late PauseWorld world;
          late AgentView claude;

          setUpAll(() async {
            (world, claude) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-unread',
            );
            final accounts = ProviderAccounts(
              logins: {
                AgentKind.codex: [
                  '/bin/sh',
                  '-c',
                  'echo "no network" >&2; exit 1',
                ],
              },
            );
            addTearDown(accounts.close);
            world.agents.loginStatus = accounts.loginStatus;
          });

          group('when your message "Look again." goes,', () {
            setUpAll(() async {
              await world.agents.sendToChat(claude.chatId, 'Look again.');
              await movedAgentIn(
                world,
                claude.chatId,
                left: claude,
                session: 's738-unread-codex',
                path: await newTranscript('s738-unread-codex'),
              );
            });

            test(
              'then the chat moves to Codex, as nothing says it can\'t.',
              () {
                expect(
                  world.list.rowOf(claude.chatId)?.agentKind,
                  AgentKind.codex,
                );
              },
            );
          });
        },
      );

      group(
        'Given Claude idle after a turn on session "s738-two", with Codex picked to take it over, the first read of its login slow and any other at once,',
        () {
          late PauseWorld world;
          late AgentView claude;
          late Completer<void> slow;

          setUpAll(() async {
            (world, claude) = await picked(
              AgentKind.claude,
              AgentKind.codex,
              session: 's738-two',
            );
            slow = Completer();
            var reads = 0;
            world.agents.loginStatus = (kind, {file, token}) async {
              if (++reads == 1) await slow.future.timeout(hangAfter);
              return const LoginStatus(loggedIn: true);
            };
          });

          group(
            'when your messages "First." and "Second." go, and that read answers,',
            () {
              late String typed;

              setUpAll(() async {
                final sent = [
                  world.agents.sendToChat(claude.chatId, 'First.'),
                  world.agents.sendToChat(claude.chatId, 'Second.'),
                ];
                await pumpEventQueue();
                slow.complete();
                await Future.wait(sent).timeout(hangAfter);
                final codex = await movedAgentIn(
                  world,
                  claude.chatId,
                  left: claude,
                  session: 's738-two-codex',
                  path: await newTranscript('s738-two-codex'),
                );
                await until(
                  () =>
                      world.typedInto(codex.id).join('\n').contains('Second.'),
                  what: 'both messages in Codex',
                );
                typed = world.typedInto(codex.id).join('\n');
              });

              test('then Codex is typed them in the order you sent them.', () {
                expect(
                  typed.indexOf('First.'),
                  allOf(isNonNegative, lessThan(typed.indexOf('Second.'))),
                );
              });
            },
          );
        },
      );
    },
  );
}
