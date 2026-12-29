import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hc_client/hc_client.dart' show HcTerminal;
import 'package:ruddr_server/src/agents/credential_files.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_shell.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/token_reads.dart';
import 'package:ruddr_server/src/team/tokens.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/given_accounts.dart';
import 'support/held_drop.dart';
import 'support/machine_world.dart';
import 'support/subscriptions.dart';

/// Each of Claude's subscriptions other than Main read with no message
/// (S223; subscriptions.md, Each subscription's windows): while no chat
/// runs on it, a hidden terminal on its token, nothing typed into it,
/// stopped at its first label with windows; as Providers opens, a minute
/// after its last read ended, and while it's out too (S663); by Ruddr
/// itself at most once each half hour; and as the server starts or it's
/// added while none of its windows are known.
void main() {
  const token = 'sk-ant-oat01-second-made-up';
  final opened = DateTime.utc(2026, 11, 28, 8);
  final drawn = DateTime.utc(2026, 11, 28, 8, 0, 9);
  final weekBack = DateTime.utc(2026, 11, 30, 1);
  final fiveHoursBack = DateTime.utc(2026, 11, 28, 12);

  /// Claude's subscriptions in [machine], as Providers reads them.
  List<ProviderSubscription> claudeIn(Machine machine) => machine.providers!
      .singleWhere((provider) => provider.vendor == AgentKind.claude)
      .subscriptions!;

  /// [subscription]'s windows: each one's kind, used share and reading.
  List<(UsageWindowKind?, double?, DateTime?)> windowsOf(
    ProviderSubscription subscription,
  ) => [
    for (final window in subscription.windows!)
      (window.kind, window.usedPercent, window.readAt),
  ];

  /// The hc calls [world] made of [terminal], by their method, in order.
  List<String> callsOf(MachineWorld world, String terminal) => [
    for (final (method, params) in world.core.calls)
      if (params['terminal'] == terminal) method,
  ];

  /// Waits for [world]'s next reading of the machine, as Providers then
  /// shows it, by WSL's memory read anew: a reading taken after now.
  Future<void> readAgain(MachineWorld world) async {
    await File(
      world.meminfo,
    ).writeAsString(meminfoOf(total: 16, available: 7));
    await until(
      () => world.machine.machine.wslUses == 9 * gib,
      what: 'the machine read again',
    );
  }

  /// Waits for Providers to show a reading of [world]'s last subscription,
  /// as the machine sends it once it took a read's label.
  Future<void> providersShowRead(MachineWorld world) => until(
    () => claudeIn(world.machine.machine).last.readAt != null,
    what: 'the reading in Providers',
  );

  withServerpod(
    'A token\'s windows, read with no message',
    (builder, _) {
      group('Given Second kept, which no chat runs on,', () {
        group('when Providers opens at 08:00,', () {
          late MachineWorld world;
          late int second;
          late Map<String, Object?> run;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
            );
            unawaited(world.machine.readProviders());
            await until(
              () => world.readTerminals.isNotEmpty,
              what: 'Second\'s read',
            );
            run = world.readsRun.single;
            await readAgain(world);
          });

          test(
            'then one terminal reads it, its shell reading Second\'s token from a file that holds it alone.',
            () {
              final argv = (run['argv']! as List).cast<String>();
              final shell = LoginShell.bash.credential(
                LaunchRecipe.credentialVariable,
              );

              expect(
                [
                  world.readsRun.length,
                  argv.take(shell.length),
                  File(argv[shell.length]).readAsStringSync(),
                ],
                [1, shell, token],
              );
            },
          );

          test(
            'then the token is in none of its command line, its environment or its labels.',
            () {
              expect(
                jsonEncode([
                  run['argv'],
                  run['env'],
                  run['labels'],
                ]).contains(token),
                isFalse,
              );
            },
          );

          test(
            'then its status line is Ruddr\'s, from the hooks\' folder, labelling its terminal as an agent\'s.',
            () {
              final argv = (run['argv']! as List).cast<String>();
              final settings =
                  jsonDecode(argv[argv.indexOf('--settings') + 1]) as Map;

              expect(
                [
                  (settings['statusLine'] as Map)['command'],
                  (run['env']! as Map)['RUDDR_HOOKS'],
                  (run['env']! as Map)['RUDDR_AGENT'],
                ],
                ['"\${RUDDR_HOOKS}"/statusline.sh', world.hooks, '1'],
              );
            },
          );

          test(
            'then Claude draws its status line again on its own, idle, within the time the read waits for windows.',
            () {
              final argv = (run['argv']! as List).cast<String>();
              final settings =
                  jsonDecode(argv[argv.indexOf('--settings') + 1]) as Map;

              expect(
                (settings['statusLine'] as Map)['refreshInterval'],
                inExclusiveRange(0, world.machine.tokenReads!.wait.inSeconds),
              );
            },
          );

          test(
            'then its terminal names Second, and a read in place of a chat.',
            () {
              final labels = (run['labels']! as Map).cast<String, String>();

              expect(
                [
                  labels[LaunchRecipe.subscriptionLabel],
                  labels[LaunchRecipe.readLabel],
                  labels[LaunchRecipe.chatLabel],
                ],
                ['$second', isNotEmpty, isNull],
              );
            },
          );

          test(
            'then the server takes a line from its terminal by the token that terminal was given, and by no other (S664).',
            () {
              final reads = world.machine.tokenReads!;
              final terminal =
                  world.gateway.terminals[world.readTerminals.single]!;
              final random = Random.secure();

              expect(
                [
                  reads.takes(
                    (run['env']! as Map)['RUDDR_TOKEN'] as String,
                    terminal,
                  ),
                  reads.takes('', terminal),
                  reads.takes(
                    newToken(random, newTokenSecret(random)),
                    terminal,
                  ),
                ],
                [true, false, false],
              );
            },
          );

          test('then Providers counts no chat on Second while it reads.', () {
            final terminal =
                world.gateway.terminals[world.readTerminals.single];

            expect(
              [terminal?.live, claudeIn(world.machine.machine).last.chats],
              [true, 0],
            );
          });
        });

        group(
          'when Providers opens at 08:00, and its read\'s status line labels its model, '
          'and after it Second\'s week 30% used and its five hours 12%, drawn at 08:00:09,',
          () {
            late MachineWorld world;
            late String read;
            late String file;
            late String own;
            late HcTerminal terminal;

            setUpAll(() async {
              final subscriptions = await keptSubscriptions(builder);
              await subscriptions.add('Second', token);
              world = await MachineWorld.start(
                now: () => opened,
                subscriptions: subscriptions,
                readsWithNoMessage: true,
              );
              final opening = world.machine.readProviders();
              await until(
                () => world.readTerminals.isNotEmpty,
                what: 'Second\'s read',
              );
              final run = world.readsRun.single;
              read = world.readTerminals.single;
              own = (run['env']! as Map)['RUDDR_TOKEN'] as String;
              terminal = world.gateway.terminals[read]!;
              final argv = (run['argv']! as List).cast<String>();
              file =
                  argv[LoginShell.bash
                      .credential(LaunchRecipe.credentialVariable)
                      .length];
              world.terminals.label(read, {
                'ruddr.model': 'claude-haiku-4-5',
                'ruddr.effort': '',
              });
              world.limits(
                read,
                limitsLabelOf([
                  weekWindow(used: 30, resetsAt: weekBack),
                  fiveHoursWindow(used: 12, resetsAt: fiveHoursBack),
                ], at: drawn),
              );
              await untilDone(opening, 'Providers\' reads');
              await providersShowRead(world);
            });

            test(
              'then Providers shows Second\'s week 30% used and its five hours 12%, read at 08:00:09.',
              () {
                final second = claudeIn(world.machine.machine).last;

                expect(
                  [windowsOf(second).toSet(), second.readAt],
                  [
                    {
                      (UsageWindowKind.week, 30.0, drawn),
                      (UsageWindowKind.fiveHours, 12.0, drawn),
                    },
                    drawn,
                  ],
                );
              },
            );

            test(
              'then its terminal is stopped, then removed, and hc holds it no more.',
              () {
                expect(
                  [
                    [
                      for (final method in callsOf(world, read))
                        if (method == 'terminal.kill' ||
                            method == 'terminal.rm')
                          method,
                    ],
                    world.gateway.terminals[read],
                  ],
                  [
                    ['terminal.kill', 'terminal.rm'],
                    isNull,
                  ],
                );
              },
            );

            test('then nothing was typed into it.', () {
              expect(
                callsOf(world, read).where(
                  (method) =>
                      method == 'terminal.send' || method == 'terminal.keys',
                ),
                isEmpty,
              );
            });

            test(
              'then the server takes no line by the token its terminal was given, as the read ended (S664).',
              () {
                expect(world.machine.tokenReads!.takes(own, terminal), isFalse);
              },
            );

            test('then its token\'s file is gone.', () {
              expect(File(file).existsSync(), isFalse);
            });
          },
        );
      });

      group(
        'Given Second kept, which no chat runs on, '
        'and fish as your login shell, with the server at http://localhost:8741/, the CLI at /opt/ruddr/bin/ruddr and hc at /opt/hc/bin/hc,',
        () {
          group('when Providers opens at 08:00,', () {
            late MachineWorld world;
            late Map<String, Object?> run;

            setUpAll(() async {
              final subscriptions = await keptSubscriptions(builder);
              await subscriptions.add('Second', token);
              world = await MachineWorld.start(
                now: () => opened,
                subscriptions: subscriptions,
                readsWithNoMessage: true,
                readPaths: LaunchPaths(
                  shell: LoginShell.of('/usr/bin/fish'),
                  server: 'http://localhost:8741/',
                  cli: '/opt/ruddr/bin/ruddr',
                  hc: '/opt/hc/bin/hc',
                ),
              );
              unawaited(world.machine.readProviders());
              await until(
                () => world.readTerminals.isNotEmpty,
                what: 'Second\'s read',
              );
              run = world.readsRun.single;
            });

            test(
              'then its terminal runs through fish, reading Second\'s token from its file, and finding ruddr and hc by those paths where your profile left them off PATH.',
              () {
                final argv = (run['argv']! as List).cast<String>();
                final shell = LoginShell.of('/usr/bin/fish').credential(
                  LaunchRecipe.credentialVariable,
                  reached: {'ruddr': 'RUDDR_CLI', 'hc': 'RUDDR_HC'},
                );

                expect(
                  [
                    argv.take(shell.length),
                    File(argv[shell.length]).readAsStringSync(),
                  ],
                  [shell, token],
                );
              },
            );

            test(
              'then its terminal is given the server\'s address, and the CLI\'s and hc\'s full paths.',
              () {
                final env = (run['env']! as Map).cast<String, String>();

                expect(
                  [env['RUDDR_SERVER'], env['RUDDR_CLI'], env['RUDDR_HC']],
                  [
                    'http://localhost:8741/',
                    '/opt/ruddr/bin/ruddr',
                    '/opt/hc/bin/hc',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on, its read\'s status line labelling its week 30% used,',
        () {
          late DateTime now;
          late MachineWorld world;
          late int second;

          setUp(() async {
            now = opened;
            final subscriptions = await keptSubscriptions(builder);
            second = (await subscriptions.add('Second', token)).id!;
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: drawn),
            );
          });

          test(
            'when Providers opens at 08:00, its read ending then, and again at 08:00:59, '
            'then Second is read once.',
            () async {
              await world.machine.readProviders();
              now = DateTime.utc(2026, 11, 28, 8, 0, 59);
              await world.machine.readProviders();

              expect(world.readsRun, hasLength(1));
            },
          );

          test(
            'when Providers opens at 08:00, its read ending then, and again at 08:01, '
            'then Second is read twice (S663).',
            () async {
              await world.machine.readProviders();
              now = DateTime.utc(2026, 11, 28, 8, 1);
              await world.machine.readProviders();

              expect(world.readsRun, hasLength(2));
            },
          );

          test(
            'when Providers opens at 08:00 and Ruddr reads Second by itself at 08:29, '
            'then Second is read once.',
            () async {
              await world.machine.readProviders();
              now = DateTime.utc(2026, 11, 28, 8, 29);
              await world.machine.tokenReads!.read(second);

              expect(world.readsRun, hasLength(1));
            },
          );

          test(
            'when Providers opens at 08:00 and Ruddr reads Second by itself at 08:30, '
            'then Second is read twice.',
            () async {
              await world.machine.readProviders();
              now = DateTime.utc(2026, 11, 28, 8, 30);
              await world.machine.tokenReads!.read(second);

              expect(world.readsRun, hasLength(2));
            },
          );

          test(
            'when Providers opens at 08:00, '
            'then as its read returns, Second\'s row says no read under way, nor one that brought no windows, its windows read (S663).',
            () async {
              await world.machine.readProviders();

              final row = claudeIn(world.machine.machine).last;
              expect(
                (row.lookingSince, row.lookedAt, row.readAt != null),
                (null, null, true),
              );
            },
          );

          test(
            'when Providers opens at 08:00, and again at 08:01, that read bringing the same figures, '
            'then Second\'s row says its last read brought its windows at 08:01 (L660).',
            () async {
              await world.machine.readProviders();
              now = DateTime.utc(2026, 11, 28, 8, 1);
              await world.machine.readProviders();

              final row = claudeIn(world.machine.machine).last;
              expect(
                (row.lookingSince, row.lookedAt, row.broughtAt),
                (null, null, DateTime.utc(2026, 11, 28, 8, 1)),
              );
            },
          );
        },
      );

      group(
        'Given Second, a chat on it whose status line labelled its week 30% used at 07:59, '
        'and its read\'s status line labelling its week 64% used,',
        () {
          final labelled = DateTime.utc(2026, 11, 28, 7, 59);
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 64, resetsAt: weekBack),
              ], at: drawn),
            );
            final chat = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(
              chat,
              limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: labelled),
            );
            await hcHolds(
              world.gateway,
              address: chat,
              shows: (terminal) => terminal.labels['ruddr.limits'] != null,
            );
          });

          group('when Providers opens at 08:00,', () {
            setUpAll(() async {
              await world.machine.readProviders();
            });

            test('then no read runs.', () {
              expect(world.readsRun, isEmpty);
            });

            test(
              'then Second\'s windows are its chat\'s, its week 30% used, read at 07:59.',
              () {
                expect(windowsOf(claudeIn(world.machine.machine).last), [
                  (UsageWindowKind.week, 30.0, labelled),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on and no terminal labelled the windows of, '
        'and its read\'s status line labelling its week 30% used at 08:00:09,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => drawn,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: drawn),
            );
          });

          group('when the server starts,', () {
            setUpAll(() async {
              await world.machine.readUnread();
              await providersShowRead(world);
            });

            test('then Second is read once, with no message.', () {
              expect(world.readsRun, hasLength(1));
            });

            test(
              'then Providers shows Second\'s week 30% used, read at 08:00:09.',
              () {
                expect(windowsOf(claudeIn(world.machine.machine).last), [
                  (UsageWindowKind.week, 30.0, drawn),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Second, whose chat ended after its status line labelled its week 30% used at 07:59, its terminal kept,',
        () {
          final labelled = DateTime.utc(2026, 11, 28, 7, 59);
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 64, resetsAt: weekBack),
              ], at: drawn),
            );
            final chat = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(
              chat,
              limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: labelled),
            );
            await hcHolds(
              world.gateway,
              address: chat,
              shows: (terminal) => terminal.labels['ruddr.limits'] != null,
            );
            world.terminals.exit(chat, exitCode: 0);
            await hcHolds(
              world.gateway,
              address: chat,
              shows: (terminal) => !terminal.live,
            );
          });

          test(
            'when the server starts, '
            'then no read runs, as Second\'s windows are known.',
            () async {
              await world.machine.readUnread();

              expect(world.readsRun, isEmpty);
            },
          );
        },
      );

      group(
        'Given none kept besides Main, and each read\'s status line labelling its week 30% used at 08:00:09,',
        () {
          late MachineWorld world;
          late Future<ProviderSubscription> Function(String name) add;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            world = await MachineWorld.start(
              now: () => drawn,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: drawn),
            );
            add = (name) async {
              final row = await subscriptions.add(name, token);
              await until(
                () => claudeIn(
                  world.machine.machine,
                ).any((each) => each.id == row.id && each.readAt != null),
                what: '$name\'s windows',
              );
              return claudeIn(
                world.machine.machine,
              ).singleWhere((each) => each.id == row.id);
            };
          });

          test(
            'when Second is added, '
            'then it\'s read with no message, its week 30% used, read at 08:00:09.',
            () async {
              final second = await add('Second');

              expect(
                [world.readsRun.length, windowsOf(second)],
                [
                  1,
                  [(UsageWindowKind.week, 30.0, drawn)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given Second kept, which no chat runs on, its read\'s status line labelling none, and reads that wait a moment for one,',
        () {
          late MachineWorld world;
          late String read;
          late String file;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
              readWait: const Duration(milliseconds: 300),
            );
          });

          group('when Providers opens,', () {
            setUpAll(() async {
              await world.machine.readProviders();
              read = world.readTerminals.single;
              file =
                  (world.readsRun.single['argv']! as List)[LoginShell.bash
                          .credential(LaunchRecipe.credentialVariable)
                          .length]
                      as String;
            });

            test(
              'then its terminal is stopped, then removed, and hc holds it no more.',
              () {
                expect(
                  [
                    [
                      for (final method in callsOf(world, read))
                        if (method == 'terminal.kill' ||
                            method == 'terminal.rm')
                          method,
                    ],
                    world.gateway.terminals[read],
                  ],
                  [
                    ['terminal.kill', 'terminal.rm'],
                    isNull,
                  ],
                );
              },
            );

            test('then its token\'s file is gone.', () {
              expect(File(file).existsSync(), isFalse);
            });

            test('then Second has no windows.', () {
              expect(windowsOf(claudeIn(world.machine.machine).last), isEmpty);
            });
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on, its read\'s status line labelling none, and reads that wait a moment for one,',
        () {
          late DateTime now;
          late MachineWorld world;
          late ProviderSubscription during;

          setUpAll(() async {
            now = opened;
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => now,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
              readWait: const Duration(milliseconds: 300),
            );
          });

          group('when Providers opens at 08:00, its read ending at 08:00:30,', () {
            setUpAll(() async {
              final read = world.machine.readProviders();
              await until(
                () => claudeIn(world.machine.machine).last.lookingSince != null,
                what: 'Second\'s read under way in Providers',
              );
              during = claudeIn(world.machine.machine).last;
              now = DateTime.utc(2026, 11, 28, 8, 0, 30);
              await read;
              await until(
                () => claudeIn(world.machine.machine).last.lookingSince == null,
                what: 'Second\'s read ended in Providers',
              );
            });

            test(
              'then while it ran, Second\'s row said a read under way since 08:00 (S663).',
              () {
                expect((during.lookingSince, during.lookedAt), (opened, null));
              },
            );

            test(
              'then Second\'s row says its last read ended at 08:00:30 with no windows (S663).',
              () {
                final row = claudeIn(world.machine.machine).last;
                expect(
                  (row.lookingSince, row.lookedAt, row.broughtAt),
                  (
                    null,
                    DateTime.utc(2026, 11, 28, 8, 0, 30),
                    null,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given Second, a chat on it whose status line labelled its week 100% used, resetting Nov 30 at 01:00, '
        'and its read\'s status line labelling its week 30% used,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: drawn),
            );
            final chat = await world.agent(
              AgentKind.claude,
              chatId: 2,
              subscription: second.id,
            );
            world.limits(
              chat,
              limitsLabelOf([
                weekWindow(used: 100, resetsAt: weekBack),
              ], at: DateTime.utc(2026, 11, 28, 7, 59)),
            );
            await until(
              () => claudeIn(world.machine.machine).last.outUntil != null,
              what: 'Second out in Providers',
            );
          });

          group('when Providers opens at 08:00,', () {
            setUpAll(() async {
              await world.machine.readProviders();
              await until(
                () => claudeIn(world.machine.machine).last.outUntil == null,
                what: 'Second with room in Providers',
              );
            });

            test('then Second is read once, its chat on it (S663).', () {
              expect(world.readsRun, hasLength(1));
            });

            test(
              'then Second has room, its week 30% used as its read labelled it.',
              () {
                expect(windowsOf(claudeIn(world.machine.machine).last), [
                  (UsageWindowKind.week, 30.0, drawn),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on and no terminal labelled the windows of, its read\'s status line labelling its week 30% used, '
        'and hc not up as the server starts,',
        () {
          late MachineWorld world;

          setUp(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => drawn,
              subscriptions: subscriptions,
              readsShow: (_) => limitsLabelOf([
                weekWindow(used: 30, resetsAt: weekBack),
              ], at: drawn),
              hcDown: true,
            );
          });

          test(
            'when the server\'s start reads, and hc comes up only after its first try to reach it, '
            'then Second is read once, with no message.',
            () async {
              final starting = world.machine.readUnread();
              final reached = await world.gateway.firstTry;
              await world.hcComesBack();
              await untilDone(starting, 'the start\'s reads');

              expect([reached, world.readsRun.length], [false, 1]);
            },
          );

          test(
            'when the server\'s start reads, and Providers opens before hc comes up, '
            'then once it\'s up Second is read once, with no message.',
            () async {
              final starting = world.machine.readUnread();
              await world.machine.readProviders();
              await world.hcComesBack();
              await untilDone(starting, 'the start\'s reads');

              expect(world.readsRun, hasLength(1));
            },
          );
        },
      );

      group(
        'Given none kept besides Main, hc not up as the server starts, and a read\'s token\'s file that takes long to remove,',
        () {
          late HeldDrop drop;
          late Subscriptions subscriptions;
          late MachineWorld world;

          setUp(() async {
            drop = HeldDrop();
            addTearDown(drop.release);
            subscriptions = await keptSubscriptions(builder);
            world = await drop.run(
              () => MachineWorld.start(
                now: () => drawn,
                subscriptions: subscriptions,
                readsShow: (_) => limitsLabelOf([
                  weekWindow(used: 30, resetsAt: weekBack),
                ], at: drawn),
                hcDown: true,
              ),
            );
          });

          test(
            'when Second is added, and hc comes up while any read asked for it then still ends, '
            'then Second is read once, with no message (L576).',
            () async {
              final starting = world.machine.readUnread();
              final second = await subscriptions.add('Second', token);
              await pumpEventQueue();
              await until(
                () =>
                    drop.reached ||
                    world.machine.tokenReads!.lookingSince(second.id!) == null,
                what: 'a read asked before hc came up to fail, or none',
              );
              await world.hcComesBack();
              await pumpEventQueue();
              drop.release();
              await untilDone(starting, 'the start\'s reads');

              expect(world.readsRun, hasLength(1));
            },
          );
        },
      );

      group(
        'Given a read\'s terminal a server before left running on Second, '
        'and hc not up as the server starts,',
        () {
          late MachineWorld world;
          late String left;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
              readWait: const Duration(milliseconds: 300),
              hcDown: true,
            );
            left = world.readLeftOn(second.id!);
          });

          group('when hc comes up, telling the server its terminals,', () {
            setUpAll(() async {
              await world.hcComesBack();
              await until(
                () => !world.terminals.records.containsKey(left),
                what: 'the read left removed',
              );
            });

            test('then that terminal is stopped, then removed.', () {
              expect(
                [
                  for (final method in callsOf(world, left))
                    if (method == 'terminal.kill' || method == 'terminal.rm')
                      method,
                ],
                ['terminal.kill', 'terminal.rm'],
              );
            });
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on, its read under way as Providers opened, '
        'and a read\'s terminal a server before left running on it too,',
        () {
          late MachineWorld world;
          late Future<void> opening;
          late String read;
          late String left;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
            );
            opening = world.machine.readProviders();
            await until(
              () => world.readTerminals.isNotEmpty,
              what: 'Second\'s read',
            );
            read = world.readTerminals.single;
            left = world.readLeftOn(second.id!);
          });

          group(
            'when hc comes back, telling the server its terminals again, '
            'and after it Second\'s read labels its week 30% used,',
            () {
              setUpAll(() async {
                await world.hcComesBack();
                await until(
                  () => !world.terminals.records.containsKey(left),
                  what: 'the read left removed',
                );
                world.limits(
                  read,
                  limitsLabelOf([
                    weekWindow(used: 30, resetsAt: weekBack),
                  ], at: drawn),
                );
                await untilDone(opening, 'Second\'s read');
                await providersShowRead(world);
              });

              test(
                'then Second\'s read ran on until its windows came, Providers showing its week 30% used.',
                () {
                  expect(windowsOf(claudeIn(world.machine.machine).last), [
                    (UsageWindowKind.week, 30.0, drawn),
                  ]);
                },
              );

              test('then the read left is stopped, then removed.', () {
                expect(
                  [
                    for (final method in callsOf(world, left))
                      if (method == 'terminal.kill' || method == 'terminal.rm')
                        method,
                  ],
                  ['terminal.kill', 'terminal.rm'],
                );
              });
            },
          );
        },
      );

      group('Given Second kept, which no chat runs on,', () {
        late MachineWorld world;

        setUpAll(() async {
          final subscriptions = await keptSubscriptions(builder);
          await subscriptions.add('Second', token);
          world = await MachineWorld.start(
            now: () => opened,
            subscriptions: subscriptions,
            readsWithNoMessage: true,
          );
        });

        group(
          'when Providers opens, and hc\'s connection goes after it ran the read\'s terminal and before it answered, '
          'and hc comes back holding that terminal live,',
          () {
            late String read;

            setUpAll(() async {
              final answer = world.core.onCall;
              final ran = Completer<String>();
              world.core.onCall = (method, params) {
                final answered = answer(method, params);
                if (method != 'terminal.run') return answered;
                world.core.onCall = answer;
                ran.complete(world.terminals.records.keys.last);
                unawaited(world.core.down());
                return FakeHcCore.noReply;
              };
              final opening = world.machine.readProviders();
              read = await untilDone(ran.future, 'the read\'s terminal');
              await untilDone(opening, 'Providers\' reads');
              await world.hcComesBack();
              await until(
                () => !world.terminals.records.containsKey(read),
                what: 'the read removed',
              );
            });

            test('then that terminal is stopped, then removed.', () {
              expect(
                [
                  for (final method in callsOf(world, read))
                    if (method == 'terminal.kill' || method == 'terminal.rm')
                      method,
                ],
                ['terminal.kill', 'terminal.rm'],
              );
            });
          },
        );
      });

      group(
        'Given Second kept, which no chat runs on, its read under way in the agents\' hc, '
        'and the agents\' service ending the reads before hc\'s connection, as the server has it,',
        () {
          late ChatWorld world;
          late String read;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            final second = await subscriptions.add('Second', token);
            final folder = await Directory.systemTemp.createTemp('reads.');
            addTearDown(() => folder.delete(recursive: true));
            world = await ChatWorld.start(
              builder,
              subscriptions: subscriptions,
            );
            final reads = TokenReads(
              gateway: world.agents.gateway,
              subscriptions: subscriptions,
              hooksDirectory: '${folder.path}/hooks',
              folder: '${folder.path}/reads',
              credentials: CredentialFiles('${folder.path}/credentials'),
            )..start();
            addTearDown(reads.close);
            world.agents.beforeHcStops = reads.close;
            unawaited(reads.read(second.id!));
            read = (await hcHolds(
              world.agents.gateway,
              shows: (terminal) =>
                  terminal.labels.containsKey(LaunchRecipe.readLabel),
              what: 'Second\'s read',
            )).address;
          });

          group('when the agents\' service closes, as the server stops,', () {
            setUpAll(() async {
              await untilDone(world.agents.close(), 'the agents\' close');
            });

            test(
              'then the read\'s terminal was stopped, then removed, and hc holds it no more.',
              () {
                expect(
                  [
                    [
                      for (final (method, params) in world.core.calls)
                        if (params['terminal'] == read &&
                            (method == 'terminal.kill' ||
                                method == 'terminal.rm'))
                          method,
                    ],
                    world.terminals.records.containsKey(read),
                  ],
                  [
                    ['terminal.kill', 'terminal.rm'],
                    false,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given Second kept, which no chat runs on, its read under way as Providers opened, waiting two minutes for a label with windows,',
        () {
          late MachineWorld world;
          late String read;
          late String file;

          setUpAll(() async {
            final subscriptions = await keptSubscriptions(builder);
            await subscriptions.add('Second', token);
            world = await MachineWorld.start(
              now: () => opened,
              subscriptions: subscriptions,
              readsWithNoMessage: true,
              readWait: const Duration(minutes: 2),
            );
            unawaited(world.machine.readProviders());
            await until(
              () => world.readTerminals.isNotEmpty,
              what: 'Second\'s read',
            );
            read = world.readTerminals.single;
            file =
                (world.readsRun.single['argv']! as List)[LoginShell.bash
                        .credential(LaunchRecipe.credentialVariable)
                        .length]
                    as String;
          });

          group('when the reads close, as the server stops,', () {
            setUpAll(() async {
              await untilDone(
                world.machine.tokenReads!.close(),
                'the reads closed',
              );
            });

            test(
              'then its terminal is stopped, then removed, and hc holds it no more.',
              () {
                expect(
                  [
                    [
                      for (final method in callsOf(world, read))
                        if (method == 'terminal.kill' ||
                            method == 'terminal.rm')
                          method,
                    ],
                    world.gateway.terminals[read],
                  ],
                  [
                    ['terminal.kill', 'terminal.rm'],
                    isNull,
                  ],
                );
              },
            );

            test('then its token\'s file is gone.', () {
              expect(File(file).existsSync(), isFalse);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
