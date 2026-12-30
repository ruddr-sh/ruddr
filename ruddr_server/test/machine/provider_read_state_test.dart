import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_accounts.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';
import 'support/subscriptions.dart';

/// How each agent's usage stands in Providers (S285; other-agents.md,
/// Usage, read alike): read, with when; failed, with why, in its reader's
/// words, and when (S286), until a read works again; or not on this
/// machine. An agent not
/// read yet has no row, as before. The accounts are the players of Codex's
/// recorded kit (S179), Codex's stand-in for the failure and the reset no
/// live run records (fake_accounts.dart), and Antigravity's answers as
/// its `/usage` gives them.
void main() {
  final codex = Player(Kit.named('codex'));
  final now = DateTime.utc(2026, 11, 10, 9);

  /// [providers]' vendors, states, failures and readings.
  List<List<Object?>> statesOf(List<ProviderReading> providers) => [
    for (final provider in providers)
      [provider.vendor, provider.state, provider.failure, provider.readAt],
  ];

  /// [event]'s vendors, states, and when their reads failed, as the app
  /// reads them off the wire.
  List<List<Object?>> failedAtOf(MachineEvent event) => [
    for (final provider in onTheWire(event).providers!)
      [provider.vendor, provider.state, provider.failedAt],
  ];

  /// A scratch folder, gone after the test or group that made it.
  Future<String> scratch() async {
    final folder = await Directory.systemTemp.createTemp('read-state.');
    addTearDown(() => folder.delete(recursive: true));
    return folder.path;
  }

  group(
    'Given Codex\'s rollout of Nov 10 reading its week 20% used at 08:30, '
    'and Codex\'s recorded account, logged out,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {AgentKind.codex: codex.program('usage/logged_out.jsonl')},
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.rollout('2026/11/10', 'rollout-a.jsonl', [
          tokenCount(
            DateTime.utc(2026, 11, 10, 8, 30),
            used: 20,
            resetsAt: DateTime.utc(2026, 11, 15),
          ),
        ], modified: DateTime.utc(2026, 11, 10, 8, 30));
        await until(
          () => world.machine.machine.remaining?.isNotEmpty ?? false,
        );
      });

      test(
        'when Providers opens, '
        'then Codex reads as failed, with Codex\'s refusal, its week read at 08:30 standing, 20% used.',
        () async {
          await world.machine.readProviders();

          expect(
            [
              ...statesOf(world.machine.machine.providers!),
              for (final window in world.machine.machine.remaining!)
                windowOf(window),
            ],
            [
              [
                AgentKind.codex,
                ProviderReadState.failed,
                'Codex refused: codex account authentication required to read rate limits',
                DateTime.utc(2026, 11, 10, 8, 30),
              ],
              [
                AgentKind.codex,
                UsageWindowKind.week,
                null,
                20.0,
                DateTime.utc(2026, 11, 15),
                DateTime.utc(2026, 11, 10, 8, 30),
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s recorded account, logged out, read as Providers opened,',
    () {
      late String program;
      late MachineWorld world;
      late List<List<Object?>> failed;

      setUp(() async {
        final folder = await scratch();
        program = await codex.script(
          folder,
          'codex',
          'usage/logged_out.jsonl',
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {
              AgentKind.codex: [program],
            },
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.machine.readProviders();
        failed = statesOf(world.machine.machine.providers!);
      });

      test(
        'when Codex logs in, as its recorded account logged in, and Providers opens again, '
        'then Codex, failed with Codex\'s refusal and no windows before, reads as read at 08:50, with no failure.',
        () async {
          await codex.script(
            File(program).parent.path,
            'codex',
            'usage/logged_in.jsonl',
          );
          await world.machine.readProviders();

          expect(
            [failed, statesOf(world.machine.machine.providers!)],
            [
              [
                [
                  AgentKind.codex,
                  ProviderReadState.failed,
                  'Codex refused: codex account authentication required to read rate limits',
                  null,
                ],
              ],
              [
                [
                  AgentKind.codex,
                  ProviderReadState.read,
                  null,
                  DateTime.utc(2026, 11, 10, 8, 50),
                ],
              ],
            ],
          );
        },
      );
    },
  );

  test(
    'Given Codex\'s recorded account, logged out, and the machine\'s clock at 09:00, '
    'when Providers opens, '
    'then the app reads Codex as failed at 09:00.',
    () async {
      final world = await MachineWorld.start(
        accounts: ProviderAccounts(
          reads: {AgentKind.codex: codex.program('usage/logged_out.jsonl')},
          now: () => DateTime.utc(2026, 11, 10, 9),
        ),
        now: () => DateTime.utc(2026, 11, 10, 9),
      );

      await world.machine.readProviders();
      final machine = await untilDone(
        world.machine.watch().first,
        'the machine',
      );

      expect(failedAtOf(machine), [
        [
          wire.AgentKind.codex,
          wire.ProviderReadState.failed,
          DateTime.utc(2026, 11, 10, 9),
        ],
      ]);
    },
  );

  group(
    'Given Codex\'s recorded account, logged out, read as Providers opened at 09:00,',
    () {
      late String program;
      late DateTime clock;
      late MachineWorld world;
      late List<List<Object?>> failed;

      setUp(() async {
        program = await codex.script(
          await scratch(),
          'codex',
          'usage/logged_out.jsonl',
        );
        clock = DateTime.utc(2026, 11, 10, 9);
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {
              AgentKind.codex: [program],
            },
            now: () => clock,
          ),
          now: () => clock,
        );
        await world.machine.readProviders();
        failed = failedAtOf(
          await untilDone(world.machine.watch().first, 'the machine'),
        );
      });

      test(
        'when Providers opens again at 09:10, '
        'then the app reads Codex, failed at 09:00, as failed at 09:10.',
        () async {
          clock = DateTime.utc(2026, 11, 10, 9, 10);
          await world.machine.readProviders();
          final machine = await untilDone(
            world.machine.watch().first,
            'the machine',
          );

          expect(
            [failed, failedAtOf(machine)],
            [
              [
                [
                  wire.AgentKind.codex,
                  wire.ProviderReadState.failed,
                  DateTime.utc(2026, 11, 10, 9),
                ],
              ],
              [
                [
                  wire.AgentKind.codex,
                  wire.ProviderReadState.failed,
                  DateTime.utc(2026, 11, 10, 9, 10),
                ],
              ],
            ],
          );
        },
      );

      test(
        'when Codex logs in, as its recorded account logged in, and Providers opens again at 09:10, '
        'then the app reads Codex, failed at 09:00, as read, with no time it failed.',
        () async {
          await codex.script(
            File(program).parent.path,
            'codex',
            'usage/logged_in.jsonl',
          );
          clock = DateTime.utc(2026, 11, 10, 9, 10);
          await world.machine.readProviders();
          final machine = await untilDone(
            world.machine.watch().first,
            'the machine',
          );

          expect(
            [failed, failedAtOf(machine)],
            [
              [
                [
                  wire.AgentKind.codex,
                  wire.ProviderReadState.failed,
                  DateTime.utc(2026, 11, 10, 9),
                ],
              ],
              [
                [wire.AgentKind.codex, wire.ProviderReadState.read, null],
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex\'s app server ending before it answers its account\'s read, read as Providers opened,',
    () {
      late FakeAccounts accounts;
      late MachineWorld world;
      late List<(AgentKind?, ProviderReadState?)> failed;

      setUp(() async {
        accounts = await FakeAccounts.start();
        await accounts.codexFails('exit');
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {AgentKind.codex: accounts.codex},
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.machine.readProviders();
        failed = [
          for (final provider in world.machine.machine.providers!)
            (provider.vendor, provider.state),
        ];
      });

      test(
        'when its account holds its week 80% used and 2 resets again, and you Reset now, '
        'then Codex, failed before, reads as read at 08:50, with no failure and 1 reset left.',
        () async {
          await accounts.codexHolds(
            rateLimits: {
              'primary': codexWindow(
                used: 80,
                minutes: 10080,
                resetsAt: DateTime.utc(2026, 11, 15),
              ),
            },
            resetsLeft: 2,
          );
          await world.machine.resetUsage(AgentKind.codex);

          expect(
            [
              failed,
              [
                for (final provider in world.machine.machine.providers!)
                  [
                    provider.vendor,
                    provider.state,
                    provider.failure,
                    provider.readAt,
                    provider.resetsLeft,
                  ],
              ],
            ],
            [
              [(AgentKind.codex, ProviderReadState.failed)],
              [
                [
                  AgentKind.codex,
                  ProviderReadState.read,
                  null,
                  DateTime.utc(2026, 11, 10, 8, 50),
                  1,
                ],
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Antigravity\'s account answering its Gemini models\' week 38% used, read as Providers opened at 08:50,',
    () {
      late File answer;
      late MachineWorld world;
      late List<List<Object?>> read;

      setUp(() async {
        answer = File('${await scratch()}/usage.json');
        await answer.writeAsString(
          '${jsonEncode({
            'status': 'SUCCESS',
            'command': {
              'name': 'usage',
              'data': {
                'groups': [
                  {
                    'name': 'Gemini Models',
                    'buckets': [
                      {'window': 'weekly', 'remaining_fraction': 0.62},
                    ],
                  },
                ],
              },
            },
          })}\n',
        );
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {
              AgentKind.antigravity: ['/bin/cat', answer.path],
            },
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        await world.machine.readProviders();
        read = statesOf(world.machine.machine.providers!);
      });

      test(
        'when its answer fails, "authentication failed or timed out", and Providers opens again, '
        'then Antigravity, read at 08:50 before, reads as failed, with its words, its week read at 08:50 standing.',
        () async {
          await answer.writeAsString(
            '${jsonEncode({'status': 'ERROR', 'error': 'authentication failed or timed out'})}\n',
          );
          await world.machine.readProviders();

          expect(
            [
              read,
              statesOf(world.machine.machine.providers!),
              [
                for (final window in world.machine.machine.remaining!)
                  [
                    window.vendor,
                    window.name,
                    window.usedPercent,
                    window.readAt,
                  ],
              ],
            ],
            [
              [
                [
                  AgentKind.antigravity,
                  ProviderReadState.read,
                  null,
                  DateTime.utc(2026, 11, 10, 8, 50),
                ],
              ],
              [
                [
                  AgentKind.antigravity,
                  ProviderReadState.failed,
                  'authentication failed or timed out',
                  DateTime.utc(2026, 11, 10, 8, 50),
                ],
              ],
              [
                [
                  AgentKind.antigravity,
                  'Gemini Models',
                  38.0,
                  DateTime.utc(2026, 11, 10, 8, 50),
                ],
              ],
            ],
          );
        },
      );
    },
  );

  test(
    'Given Antigravity\'s account answering its error, "authentication failed or timed out", and nothing read before, '
    'when Providers opens, '
    'then Antigravity reads as failed, with its words, and no windows.',
    () async {
      final answer = File('${await scratch()}/usage.json');
      await answer.writeAsString(
        '${jsonEncode({'status': 'ERROR', 'error': 'authentication failed or timed out'})}\n',
      );
      final world = await MachineWorld.start(
        accounts: ProviderAccounts(
          reads: {
            AgentKind.antigravity: ['/bin/cat', answer.path],
          },
          now: () => DateTime.utc(2026, 11, 10, 8, 50),
        ),
        now: () => now,
      );

      await world.machine.readProviders();

      expect(statesOf(world.machine.machine.providers!), [
        [
          AgentKind.antigravity,
          ProviderReadState.failed,
          'authentication failed or timed out',
          null,
        ],
      ]);
    },
  );

  group(
    'Given a machine whose start found no agy, and no agent read yet,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          missing: [
            MachineGap(
              what: 'agy',
              words:
                  'Antigravity agents can\'t start: agy isn\'t installed. '
                  'Install it, or give its place in settings.yaml.',
            ),
          ],
          now: () => now,
        );
      });

      test(
        'when the app watches the machine, '
        'then Antigravity alone has a row, as not on this machine.',
        () async {
          final events = world.watching();
          await until(() => events.isNotEmpty);

          expect(statesOf(events.last.machine!.providers!), [
            [AgentKind.antigravity, ProviderReadState.notHere, null, null],
          ]);
        },
      );
    },
  );

  withServerpod(
    'How each agent\'s usage stands in Providers',
    (builder, _) {
      group(
        'Given the subscriptions kept, each agent\'s Main alone, and no agent read yet,',
        () {
          late MachineWorld world;

          setUpAll(() async {
            world = await MachineWorld.start(
              subscriptions: await keptSubscriptions(builder, now: () => now),
              now: () => now,
            );
          });

          test(
            'when the app watches the machine, '
            'then Claude, Codex and Grok, which take subscriptions, each have a row, for its subscriptions, with no reading and no state (S383, S572).',
            () async {
              final events = world.watching();
              await until(() => events.isNotEmpty);

              expect(statesOf(events.last.machine!.providers!), [
                [AgentKind.claude, null, null, null],
                [AgentKind.codex, null, null, null],
                [AgentKind.grok, null, null, null],
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
