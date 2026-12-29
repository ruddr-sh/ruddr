import 'package:ruddr_server/src/agents/agent_machine.dart' show MoveKind;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/restart_words.dart' show clockWords;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../team/support/team_support.dart' show runOf;
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// Grok's subscriptions in [world]'s Providers, Main first.
List<ProviderSubscription> grokRowOf(MachineWorld world) => world
    .machine
    .machine
    .providers!
    .singleWhere((row) => row.vendor == AgentKind.grok)
    .loginSubscriptions!;

/// Grok's subscriptions (S319; subscriptions.md, One machine for every
/// agent): each one a login file of its own, which a chat on it launches
/// with in `GROK_AUTH_PATH`, a path and no secret, its process reading and
/// refreshing the file in place; one on Main launches on Grok's own login.
/// A resume, and the relaunch your pick moves a chat with, take the chat's,
/// its session as it ran.
void main() {
  const login = '/srv/ruddr/logins/second/auth.json';
  const session = 'c0ffee00-0000-4000-8000-000000000319';

  /// What [run], a `terminal.run`, names in Grok's login variable.
  Object? loginIn(Map<String, Object?> run) =>
      (run['env']! as Map)['GROK_AUTH_PATH'];

  /// [run]'s argv after the login shell's own words.
  List<Object?> grokArgv(Map<String, Object?> run) =>
      (run['argv']! as List).skip(LoginShell.bash.exec.length).toList();

  withServerpod(
    'Chats on Grok\'s subscriptions',
    (builder, _) {
      group(
        'Given Grok\'s Second kept, its login file at /srv/ruddr/logins/second/auth.json, and new chats starting on it,',
        () {
          late PauseWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
            );
          });

          group('when a Grok chat launches,', () {
            late AgentView launched;
            late Map<String, Object?> run;
            late ChatListRow row;

            setUp(() async {
              launched = await world.launch(kind: AgentKind.grok);
              run = runOf(world.core, launched.chatId);
              await rowRead(
                world.list,
                launched.chatId,
                (_) => true,
                what: 'its row',
              );
              row = world.list.rowOf(launched.chatId)!;
            });

            test('then its chat runs on Second.', () {
              expect(world.chatOf(launched.chatId).subscriptionId, second);
            });

            test(
              'then hc runs Grok through the login shell, with Second\'s login file in GROK_AUTH_PATH, set again after your profile (S572).',
              () {
                expect(
                  [
                    (run['argv']! as List).take(LoginShell.bash.exec.length),
                    loginIn(run),
                  ],
                  [
                    LoginShell.bash.keeping(['GROK_AUTH_PATH']),
                    login,
                  ],
                );
              },
            );

            test('then its terminal is labelled with Second.', () {
              expect(
                (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                '$second',
              );
            });

            test(
              'then its row names Second, the subscription it runs on, with no pick waiting, as a Claude chat\'s names its own (S383).',
              () {
                expect(
                  (row.subscription, row.subscriptionPick),
                  (
                    'Second',
                    null,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given Grok\'s Second kept, its login file at /srv/ruddr/logins/second/auth.json, and new chats starting on Main,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.addLogin(AgentKind.grok, 'Second', login);
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
          });

          test(
            'when a Grok chat launches, '
            'then it runs on Grok\'s own login, with no login file in GROK_AUTH_PATH and no label of a subscription.',
            () async {
              final launched = await world.launch(kind: AgentKind.grok);
              final run = runOf(world.core, launched.chatId);

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  (run['env']! as Map).containsKey('GROK_AUTH_PATH'),
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                ],
                [isNull, false, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Grok\'s Main reading its week 30% used, resetting Dec 12, and Grok\'s Second kept, its login file at /srv/ruddr/logins/second/auth.json reading its week 60% used, resetting Dec 9, before Main\'s,',
        () {
          late PauseWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            final machine = await MachineWorld.start(
              now: () => DateTime.utc(2026, 12, 6, 9),
              subscriptions: subscriptions,
              accounts:
                  GivenAccounts(
                      grok: [
                        weekWindow(
                          used: 30,
                          resetsAt: DateTime.utc(2026, 12, 12),
                        ),
                      ],
                    )
                    ..logins[login] = [
                      weekWindow(used: 60, resetsAt: DateTime.utc(2026, 12, 9)),
                    ],
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.grok),
            );
          });

          test(
            'when a Grok chat launches, '
            'then it runs on Second, its login file in GROK_AUTH_PATH (limits/p2 A).',
            () async {
              final launched = await world.launch(kind: AgentKind.grok);
              final run = runOf(world.core, launched.chatId);

              expect(
                [world.chatOf(launched.chatId).subscriptionId, loginIn(run)],
                [second, login],
              );
            },
          );
        },
      );

      group(
        'Given Grok\'s Second kept, its login file at /srv/ruddr/logins/second/auth.json, a Grok chat launched on it, reporting session c0ffee00-0000-4000-8000-000000000319, its turn ended, paused, and new chats starting on Main since,',
        () {
          late PauseWorld world;
          late int second;
          late AgentView paused;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            int? startsOn = second;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => startsOn,
            );
            paused = await grokIn(
              world,
              session: session,
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
            await world.pauses.pause(paused.chatId);
            await until(() => world.stateOf(paused.chatId).pausedAt != null);
            startsOn = null;
          });

          group('when you resume it,', () {
            late Map<String, Object?> run;

            setUp(() async {
              await world.agents.resume(paused.chatId);
              run = runOf(world.core, paused.chatId);
            });

            test(
              'then it comes back with Second\'s login file in GROK_AUTH_PATH, its terminal labelled with Second.',
              () {
                expect(
                  [
                    loginIn(run),
                    (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                  ],
                  [login, '$second'],
                );
              },
            );

            test(
              'then it resumes session c0ffee00-0000-4000-8000-000000000319 as it ran.',
              () {
                expect(grokArgv(run), ['grok', '--resume', session, '--trust']);
              },
            );
          });
        },
      );

      group(
        'Given Grok\'s Second kept, its login file at /srv/ruddr/logins/second/auth.json, and a Grok chat on Main, reporting session c0ffee00-0000-4000-8000-000000000319, whose turn runs,',
        () {
          late PauseWorld world;
          late int second;
          late AgentView agent;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            agent = await grokIn(
              world,
              session: session,
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'working',
            );
          });

          group('when you pick Second for it, and then its turn ends,', () {
            late (int, MoveKind?) meanwhile;
            late Map<String, Object?> restart;

            setUp(() async {
              await world.agents.pickSubscription(agent.chatId, second);
              meanwhile = (
                world.runsOf(agent.chatId).length,
                world.agents.recordOf(agent.chatId)?.openMove?.kind,
              );
              world.terminals.status(agent.id, 'idle');
              await until(
                () => world.runsOf(agent.chatId).length == 2,
                what: 'its relaunch\'s run',
              );
              restart = runOf(world.core, agent.chatId);
            });

            test(
              'then while its turn ran, it was not relaunched.',
              () {
                expect(meanwhile, (1, null));
              },
            );

            test(
              'then its process restarts with Second\'s login file in GROK_AUTH_PATH, its terminal labelled with Second.',
              () {
                expect(
                  [
                    loginIn(restart),
                    (restart['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                  ],
                  [login, '$second'],
                );
              },
            );

            test(
              'then its new process resumes session c0ffee00-0000-4000-8000-000000000319 as it ran.',
              () {
                expect(grokArgv(restart), [
                  'grok',
                  '--resume',
                  session,
                  '--trust',
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Grok\'s Second kept, its login file reading its month all used until Dec 20, not read yet, and a Grok chat on Main,',
        () {
          late PauseWorld world;
          late MachineWorld machine;
          late int second;
          late AgentView agent;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            machine = await MachineWorld.start(
              now: () => DateTime.utc(2026, 12, 6, 9),
              subscriptions: subscriptions,
              accounts: GivenAccounts()
                ..logins[login] = [
                  monthWindow(used: 100, resetsAt: DateTime.utc(2026, 12, 20)),
                ],
            );
            world.agents.rooms = machine.machine;
            agent = await world.launch(kind: AgentKind.grok);
          });

          test(
            'when you pick Second for it, '
            'then the pick is refused, as Second has no month left until Dec 20, and it stays on Main.',
            () async {
              Object? failed;
              try {
                await world.agents.pickSubscription(agent.chatId, second);
              } on Object catch (error) {
                failed = error;
              }

              expect(
                [failed, world.chatOf(agent.chatId).subscriptionId],
                [
                  isA<AgentException>().having(
                    (error) => (error.kind, error.message),
                    'refusal',
                    (
                      AgentErrorKind.invalid,
                      'Second has no month left until '
                          '${clockWords(DateTime.utc(2026, 12, 20).toLocal(), now: DateTime.now())}',
                    ),
                  ),
                  isNull,
                ],
              );
            },
          );

          test(
            'when Providers reads, '
            'then it has Second out of its month until Dec 20, as its refused pick names it (S421).',
            () async {
              await machine.machine.readProviders();

              final second = grokRowOf(machine).last;
              expect(
                (second.name, second.weekOutUntil, second.weekOutWindow),
                ('Second', DateTime.utc(2026, 12, 20), RoomWindow.month),
              );
            },
          );
        },
      );

      group(
        'Given Grok\'s Second kept, its login file reading its week all used until Dec 13, not read yet, and a Grok chat on Main,',
        () {
          late PauseWorld world;
          late MachineWorld machine;
          late int second;
          late AgentView agent;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              login,
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            machine = await MachineWorld.start(
              now: () => DateTime.utc(2026, 12, 9, 9),
              subscriptions: subscriptions,
              accounts: GivenAccounts()
                ..logins[login] = [
                  weekWindow(used: 100, resetsAt: DateTime.utc(2026, 12, 13)),
                ],
            );
            world.agents.rooms = machine.machine;
            agent = await world.launch(kind: AgentKind.grok);
          });

          test(
            'when you pick Second for it, '
            'then the pick is refused, as Second has no week left until Dec 13, and it stays on Main.',
            () async {
              Object? failed;
              try {
                await world.agents.pickSubscription(agent.chatId, second);
              } on Object catch (error) {
                failed = error;
              }

              expect(
                [failed, world.chatOf(agent.chatId).subscriptionId],
                [
                  isA<AgentException>().having(
                    (error) => (error.kind, error.message),
                    'refusal',
                    (
                      AgentErrorKind.invalid,
                      'Second has no week left until '
                          '${clockWords(DateTime.utc(2026, 12, 13).toLocal(), now: DateTime.now())}',
                    ),
                  ),
                  isNull,
                ],
              );
            },
          );

          test(
            'when Providers reads, '
            'then it has Second out of its week until Dec 13, as its refused pick names it (S421).',
            () async {
              await machine.machine.readProviders();

              final second = grokRowOf(machine).last;
              expect(
                (second.name, second.weekOutUntil, second.weekOutWindow),
                ('Second', DateTime.utc(2026, 12, 13), RoomWindow.week),
              );
            },
          );
        },
      );

      group(
        'Given Claude\'s Second kept, and a Grok chat on Main,',
        () {
          late PauseWorld world;
          late int claudes;
          late AgentView agent;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            claudes = (await subscriptions.add(
              'Second',
              'sk-ant-oat01-second-made-up',
            )).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
            );
            agent = await world.launch(kind: AgentKind.grok);
          });

          test(
            'when you pick Claude\'s Second for it, '
            'then the pick is refused as no subscription of Grok\'s, and it stays on Main.',
            () async {
              Object? failed;
              try {
                await world.agents.pickSubscription(agent.chatId, claudes);
              } on Object catch (error) {
                failed = error;
              }

              expect(
                [failed, world.chatOf(agent.chatId).subscriptionId],
                [
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.notFound,
                  ),
                  isNull,
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
