import 'dart:io';

import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show TokenCheck;
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart' show listing;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/given_accounts.dart';
import '../hc/support/waits.dart';
import '../machine/support/machine_world.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// A credential per process (S203; subscriptions.md, One setup): a chat on
/// a subscription other than Main launches with its token, which its
/// launch's shell reads from a file of the server's own and removes, so
/// it's never in the command line or hc's records; one on Main launches
/// as before. A new chat starts on the one with room whose week resets
/// first, Providers' order on a tie (limits/p2 A), and a resume keeps
/// the chat's.
void main() {
  const token = 'sk-ant-oat01-second-made-up';

  withServerpod(
    'Chats on Claude\'s subscriptions',
    (builder, _) {
      /// The `terminal.run`s [world]'s hc was asked for chat [chatId], as
      /// given: argv, environment and labels.
      List<Map<String, Object?>> runsFor(PauseWorld world, int chatId) => [
        for (final (method, params) in world.core.calls)
          if (method == 'terminal.run' &&
              (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
            params,
      ];

      /// The machine's clock where it reads the windows tests give it.
      final now = DateTime.utc(2026, 11, 25, 9);

      /// Claude's subscriptions in [machine], as Providers reads them.
      List<ProviderSubscription> claudeIn(Machine machine) => machine.providers!
          .singleWhere((provider) => provider.vendor == AgentKind.claude)
          .subscriptions!;

      /// A machine at [now] on [subscriptions], Main's account reading
      /// [main], and each subscription in [others], by its id, read with
      /// no message as the server starts, its status line labelling the
      /// windows given (S223): once Providers shows those read. One not in
      /// [others] reads none.
      Future<MachineWorld> machineReading(
        Subscriptions subscriptions, {
        required List<UsageWindow> main,
        Map<int, List<UsageWindow>> others = const {},
      }) async {
        final machine = await MachineWorld.start(
          subscriptions: subscriptions,
          now: () => now,
          accounts: GivenAccounts(claude: main, at: () => now),
          readsShow: others.isEmpty
              ? null
              : (id) => switch (others[id]) {
                  final windows? => limitsLabelOf(windows, at: now),
                  null => null,
                },
        );
        await machine.machine.readUnread();
        await until(
          () => others.keys.every(
            (id) =>
                machine.machine.machine.providers?.any(
                  (provider) =>
                      provider.subscriptions?.any(
                        (row) => row.id == id && row.readAt != null,
                      ) ??
                      false,
                ) ??
                false,
          ),
          what: 'each one\'s windows',
        );
        return machine;
      }

      /// The subscription chat [chatId]'s launch in [world] ran on, by its
      /// id's label: null for Main's.
      String? launchedOn(PauseWorld world, int chatId) =>
          (runsFor(world, chatId).single['labels']!
                  as Map)[LaunchRecipe.subscriptionLabel]
              as String?;

      /// The file a launch's shell reads its token from: the word after the
      /// shell's own.
      String fileOf(Map<String, Object?> run) =>
          (run['argv']! as List)[LoginShell.bash
                  .credential(LaunchRecipe.credentialVariable)
                  .length]
              as String;

      group(
        'Given Second kept, its token made up, and new Claude chats starting on it,',
        () {
          late PauseWorld world;
          late int second;
          late String credentials;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            credentials = '${(await scratchFolder()).path}/credentials';
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: credentials,
            );
            // Each agent's new chats start on its own (MachineService
            // .startsOn): Second is Claude's.
            world.agents.startsOn = (kind, {model}) async =>
                kind == AgentKind.claude ? second : null;
          });

          group('when a Claude chat launches,', () {
            late AgentView launched;
            late Map<String, Object?> run;

            setUp(() async {
              launched = await world.launch();
              run = runsFor(world, launched.chatId).single;
            });

            test('then its chat runs on Second.', () {
              expect(world.chatOf(launched.chatId).subscriptionId, second);
            });

            test(
              'then hc runs Claude through the shell that reads its token from a file, the token alone in it.',
              () {
                expect(
                  [
                    (run['argv']! as List).take(
                      LoginShell.bash
                          .credential(LaunchRecipe.credentialVariable)
                          .length,
                    ),
                    File(fileOf(run)).readAsStringSync(),
                  ],
                  [
                    LoginShell.bash.credential(LaunchRecipe.credentialVariable),
                    token,
                  ],
                );
              },
            );

            test(
              'then the token\'s file is in the server\'s folder, readable by you alone.',
              () {
                final file = File(fileOf(run));

                expect(
                  [file.parent.path, file.statSync().modeString()],
                  [credentials, 'rw-------'],
                );
              },
            );

            test(
              'then neither the command line, the environment nor the labels hc was given hold the token.',
              () {
                expect('$run', isNot(contains(token)));
              },
            );

            test('then its terminal is labelled with Second.', () {
              expect(
                (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                '$second',
              );
            });

            test('then no line the server logged holds the token.', () {
              expect(
                world.logLines.where((line) => line.contains(token)),
                isEmpty,
              );
            });
          });

          test(
            'when a Codex chat launches, '
            'then it runs on Main, through the login shell, as Second is Claude\'s alone.',
            () async {
              final launched = await world.launch(kind: AgentKind.codex);

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  (runsFor(world, launched.chatId).single['argv']! as List)
                      .take(
                        LoginShell.bash.exec.length,
                      ),
                ],
                [isNull, LoginShell.bash.exec],
              );
            },
          );

          test(
            'when a Claude chat launches, hc refusing it, '
            'then the launch fails, and its token\'s file is gone.',
            () async {
              world.terminals.refuseRun = 'spawn_failed';
              final folder = await scratchFolder();
              Object? failed;
              try {
                await world.agents.launch(
                  LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
                );
              } on Object catch (error) {
                failed = error;
              }
              final run = world.core.calls
                  .where((call) => call.$1 == 'terminal.run')
                  .last
                  .$2;

              expect(
                [failed, File(fileOf(run)).existsSync()],
                [isNotNull, false],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, and new chats starting on Main since,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            int? startsOn = (await subscriptions.add('Second', token)).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => startsOn,
            );
            (paused, _) = await world.pausedChat('s203-on-second');
            startsOn = null;
          });

          group('when you resume it,', () {
            late List<Map<String, Object?>> runs;

            setUp(() async {
              await world.agents.resume(paused.chatId);
              runs = runsFor(world, paused.chatId);
            });

            test(
              'then it comes back through the shell that reads Second\'s token, from a file of its own.',
              () {
                expect(
                  [
                    (runs.last['argv']! as List).take(
                      LoginShell.bash
                          .credential(LaunchRecipe.credentialVariable)
                          .length,
                    ),
                    File(fileOf(runs.last)).readAsStringSync(),
                  ],
                  [
                    LoginShell.bash.credential(LaunchRecipe.credentialVariable),
                    token,
                  ],
                );
              },
            );

            test(
              'then the file its first launch left, which no shell read, is gone.',
              () {
                expect(File(fileOf(runs.first)).existsSync(), isFalse);
              },
            );
          });
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, then Second removed and Third added,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
            );
            (paused, _) = await world.pausedChat('s203-on-removed');
            await subscriptions.remove(second);
            await subscriptions.add('Third', 'third-made-up');
          });

          test(
            'when you resume it, '
            'then it comes back on Main through the login shell, never on Third.',
            () async {
              await world.agents.resume(paused.chatId);
              final run = runsFor(world, paused.chatId).last;

              expect(
                [
                  (run['argv']! as List).take(LoginShell.bash.exec.length),
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                ],
                [LoginShell.bash.exec, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, then Second removed and added again with another token,',
        () {
          const renewed = 'sk-ant-oat01-second-renewed-made-up';
          late PauseWorld world;
          late AgentView paused;
          late int again;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
            );
            (paused, _) = await world.pausedChat('s391-on-added-again');
            await subscriptions.remove(second);
            again = (await subscriptions.add('Second', renewed)).id!;
          });

          test(
            'when you resume it, '
            'then it comes back on the new Second, through the shell that reads its new token.',
            () async {
              await world.agents.resume(paused.chatId);
              final run = runsFor(world, paused.chatId).last;

              expect(
                [
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                  File(fileOf(run)).readAsStringSync(),
                ],
                ['$again', renewed],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, then Second removed and added again with another token while Claude can\'t be reached,',
        () {
          const renewed = 'sk-ant-oat01-second-renewed-made-up';
          late Subscriptions subscriptions;
          late PauseWorld world;
          late AgentView paused;
          late int again;
          late TokenCheck says;

          setUp(() async {
            says = const TokenCheck();
            subscriptions = await keptSubscriptions(
              builder,
              check: (_) async => says,
            );
            final second = (await subscriptions.add('Second', token)).id!;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () async => second,
            );
            (paused, _) = await world.pausedChat('s779-on-unconfirmed');
            await subscriptions.remove(second);
            says = const TokenCheck.untold();
            again = (await subscriptions.add('Second', renewed)).id!;
            // The check it was added with is done, and told nothing.
            await subscriptions.askAgain();
          });

          test(
            'when you resume it, '
            'then it comes back on Main through the login shell, as Claude hasn\'t confirmed the new token (S779).',
            () async {
              await world.agents.resume(paused.chatId);
              final run = runsFor(world, paused.chatId).last;

              expect(
                [
                  (run['argv']! as List).take(LoginShell.bash.exec.length),
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                ],
                [LoginShell.bash.exec, isNull],
              );
            },
          );

          test(
            'when Claude takes the new token, and you resume it, '
            'then it comes back on the new Second, through the shell that reads its new token.',
            () async {
              says = const TokenCheck();
              await subscriptions.askAgain();
              await world.agents.resume(paused.chatId);
              final run = runsFor(world, paused.chatId).last;

              expect(
                [
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                  File(fileOf(run)).readAsStringSync(),
                ],
                ['$again', renewed],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, then Second removed and Grok\'s subscription named Second added,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final folder = (await scratchFolder()).path;
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: '$folder/credentials',
              startsOn: () async => second,
            );
            (paused, _) = await world.pausedChat('s391-on-removed');
            await subscriptions.remove(second);
            await subscriptions.addLogin(
              AgentKind.grok,
              'Second',
              '$folder/grok-second/auth.json',
            );
          });

          test(
            'when you resume it, '
            'then it comes back on Main through the login shell, never on Grok\'s Second.',
            () async {
              await world.agents.resume(paused.chatId);
              final run = runsFor(world, paused.chatId).last;

              expect(
                [
                  (run['argv']! as List).take(LoginShell.bash.exec.length),
                  (run['labels']! as Map)[LaunchRecipe.subscriptionLabel],
                ],
                [LoginShell.bash.exec, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, new chats starting on it, and a file where its token\'s folder goes, so none can be written,',
        () {
          late PauseWorld world;
          late Set<int> before;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final credentials = '${(await scratchFolder()).path}/credentials';
            await File(credentials).writeAsString('in the folder\'s place');
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: credentials,
              startsOn: () async => second,
            );
            before = world.agents.chats.keys.toSet();
          });

          test(
            'when a Claude chat launches, '
            'then the launch fails as unavailable, hc runs nothing, and no chat of it is kept.',
            () async {
              Object? failed;
              try {
                await world.launch();
              } on Object catch (error) {
                failed = error;
              }

              expect(
                [
                  failed,
                  world.core.calls.where((call) => call.$1 == 'terminal.run'),
                  world.agents.chats.keys.toSet(),
                ],
                [
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.unavailable,
                  ),
                  isEmpty,
                  before,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, a Claude chat launched on it and paused, then a file put where its token\'s folder was, so none can be written,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final credentials = '${(await scratchFolder()).path}/credentials';
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: credentials,
              startsOn: () async => second,
            );
            (paused, _) = await world.pausedChat('s203-folder-gone');
            await Directory(credentials).delete(recursive: true);
            await File(credentials).writeAsString('in the folder\'s place');
          });

          test(
            'when you resume it, '
            'then the resume fails as unavailable, hc runs nothing more, and the chat stays paused.',
            () async {
              final runs = runsFor(world, paused.chatId).length;
              Object? failed;
              try {
                await world.agents.resume(paused.chatId);
              } on Object catch (error) {
                failed = error;
              }

              expect(
                [
                  failed,
                  runsFor(world, paused.chatId).length,
                  world.agents.rowOf(paused.chatId)?.pausedAt,
                ],
                [
                  isA<AgentException>().having(
                    (error) => error.kind,
                    'kind',
                    AgentErrorKind.unavailable,
                  ),
                  runs,
                  isNotNull,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, and new chats starting on Main,',
        () {
          late PauseWorld world;
          late String credentials;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            credentials = '${(await scratchFolder()).path}/credentials';
            world = await PauseWorld.start(
              builder,
              subscriptions: subscriptions,
              credentials: credentials,
            );
          });

          test(
            'when a Claude chat launches, '
            'then it runs on Main through the login shell, with no token\'s variable in its command line, environment or labels, no label of a subscription, and no token\'s file.',
            () async {
              final launched = await world.launch();
              final run = runsFor(world, launched.chatId).single;

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  (run['argv']! as List).take(LoginShell.bash.exec.length),
                  '$run',
                  (run['labels']! as Map).containsKey(
                    LaunchRecipe.subscriptionLabel,
                  ),
                  Directory(credentials).existsSync(),
                ],
                [
                  isNull,
                  LoginShell.bash.exec,
                  allOf(
                    isNot(contains(LaunchRecipe.credentialVariable)),
                    isNot(contains(token)),
                  ),
                  false,
                  false,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s account reading its week all used until Nov 27, the server just started with no Claude chat so nothing of Main read yet, and Second kept, which has room,',
        () {
          late PauseWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            final machine = await MachineWorld.start(
              subscriptions: subscriptions,
              now: () => DateTime.utc(2026, 11, 25, 9),
              accounts: GivenAccounts(
                claude: [
                  weekWindow(used: 100, resetsAt: DateTime.utc(2026, 11, 27)),
                ],
              ),
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Second, its launch reading Second\'s token.',
            () async {
              final launched = await world.launch();
              final run = runsFor(world, launched.chatId).single;

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  File(fileOf(run)).readAsStringSync(),
                ],
                [second, token],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 30, and Second kept, its week 30% used, resetting Nov 28, before Main\'s, both with room,',
        () {
          late MachineWorld machine;
          late PauseWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
              ],
              others: {
                second: [
                  fiveHoursWindow(
                    used: 10,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                  weekWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 28)),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Second, its launch labelled with Second (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [second, '$second'],
              );
            },
          );

          test(
            'when Providers opens, '
            'then it marks Second as where new chats start, and Main not (limits/p2 A).',
            () async {
              await machine.machine.readProviders();

              expect(
                [
                  for (final row in claudeIn(machine.machine.machine))
                    (row.name, row.startsNew),
                ],
                [('Main', false), ('Second', true)],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 30, and Second kept, its week 30% used, resetting Nov 28, before Main\'s, both with room, but Second\'s Fable week all used until Nov 29, and models.yaml naming Opus and Fable,',
        () {
          late PauseWorld world;
          late int second;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
              ],
              others: {
                second: [
                  fiveHoursWindow(
                    used: 10,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                  weekWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 28)),
                  modelWindow(
                    'Fable',
                    used: 100,
                    resetsAt: DateTime.utc(2026, 11, 29),
                  ),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              models: await listing(
                'claude:\n'
                '  models:\n'
                '    Opus: claude-opus-5-5\n'
                '    Fable: claude-fable-5-2\n',
              ),
            );
            // New chats start where the machine's room says, as the server
            // wires it.
            world.agents.startsOn = machine.machine.startsOn;
          });

          test(
            'when a Fable chat launches, '
            'then it starts on Main, where Fable has room (S500; subscriptions.md, A model\'s own week counts for that model\'s chats).',
            () async {
              final launched = await world.launch(model: 'Fable');

              expect(world.chatOf(launched.chatId).subscriptionId, isNull);
            },
          );

          test(
            'when an Opus chat launches, '
            'then it starts on Second, whose week resets first, Fable\'s week holding out Fable\'s chats alone (S500).',
            () async {
              final launched = await world.launch(model: 'Opus');

              expect(world.chatOf(launched.chatId).subscriptionId, second);
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 28, and Second kept, its week 30% used, resetting Nov 30, after Main\'s, both with room,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 28)),
              ],
              others: {
                second: [
                  fiveHoursWindow(
                    used: 10,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                  weekWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 30)),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Main, with no label of a subscription (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [isNull, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 30, and Second kept, its week 30% used, resetting Nov 28, before Main\'s, but its five hours all used until 12:00,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
              ],
              others: {
                second: [
                  fiveHoursWindow(
                    used: 100,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                  weekWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 28)),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Main, the one with room now (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [isNull, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used and Second kept, its week 30% used, both with room and resetting at once, Nov 28 at 00:00,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 28)),
              ],
              others: {
                second: [
                  fiveHoursWindow(
                    used: 10,
                    resetsAt: DateTime.utc(2026, 11, 25, 12),
                  ),
                  weekWindow(used: 30, resetsAt: DateTime.utc(2026, 11, 28)),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Main, first in Providers (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [isNull, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 30, and Second kept, with room, whose week no read gave yet,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
              ],
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Main, whose week\'s reset is read (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [isNull, isNull],
              );
            },
          );
        },
      );

      group(
        'Given Main\'s week 40% used, resetting Nov 30, and Second kept, with room, its week last read resetting today at 08:00, an hour ago, so its new week\'s reset isn\'t read yet,',
        () {
          late PauseWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = (await subscriptions.add('Second', token)).id!;
            final machine = await machineReading(
              subscriptions,
              main: [
                weekWindow(used: 40, resetsAt: DateTime.utc(2026, 11, 30)),
              ],
              others: {
                second: [
                  weekWindow(
                    used: 30,
                    resetsAt: DateTime.utc(2026, 11, 25, 8),
                  ),
                ],
              },
            );
            world = await PauseWorld.start(
              builder,
              core: machine.core,
              terminals: machine.terminals,
              subscriptions: subscriptions,
              credentials: '${(await scratchFolder()).path}/credentials',
              startsOn: () => machine.machine.startsOn(AgentKind.claude),
            );
          });

          test(
            'when a Claude chat launches, '
            'then it starts on Main, whose week\'s reset is read (limits/p2 A).',
            () async {
              final launched = await world.launch();

              expect(
                [
                  world.chatOf(launched.chatId).subscriptionId,
                  launchedOn(world, launched.chatId),
                ],
                [isNull, isNull],
              );
            },
          );
        },
      );

      group(
        'Given a token\'s file a launch before the server stopped left in its folder,',
        () {
          late String credentials;

          setUp(() async {
            credentials = '${(await scratchFolder()).path}/credentials';
            await Directory(credentials).create();
            await File('$credentials/7.left').writeAsString(token);
          });

          test(
            'when the server starts, '
            'then its folder holds none.',
            () async {
              await PauseWorld.start(
                builder,
                subscriptions: await keptSubscriptions(builder),
                credentials: credentials,
              );

              expect(Directory(credentials).listSync(), isEmpty);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
