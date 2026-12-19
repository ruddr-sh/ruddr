import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fake_accounts.dart';
import 'support/machine_world.dart';

/// Reset now by the agent's kind (S180; machine.md, Providers): an agent
/// that can reset its usage (AgentCan.resets), Codex, uses one of its
/// account's resets, as `machine.resetCodex` did; one that can't is
/// refused before its account is asked.
void main() {
  final now = DateTime.utc(2026, 11, 10, 9);

  group(
    'Given Codex\'s account with 2 resets left and its week 80% used, read at 08:50,',
    () {
      late MachineWorld world;
      late List<MachineEvent> events;

      setUpAll(() async {
        final accounts = await FakeAccounts.start();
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
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {AgentKind.codex: accounts.codex},
            now: () => DateTime.utc(2026, 11, 10, 8, 50),
          ),
          now: () => now,
        );
        events = world.watching();
        await world.machine.readProviders();
        await until(
          () => events.lastOrNull?.machine?.providers?.isNotEmpty ?? false,
          what: 'the machine telling Codex\'s account',
        );
      });

      group('when the owner resets the usage of the agent of kind codex,', () {
        setUpAll(() async {
          await world.machine.resetUsage(AgentKind.codex);
          await until(
            () => events.last.machine?.providers?.single.resetsLeft == 1,
            what: 'the machine telling the reset used',
          );
        });

        test('then Codex counts 1 reset left.', () {
          expect(events.last.machine!.providers!.single.resetsLeft, 1);
        });

        test(
          'then its week reads as its account read again: 0% used.',
          () {
            expect(
              events.last.machine!.remaining!.single.usedPercent,
              0.0,
            );
          },
        );
      });
    },
  );

  group(
    'Given Claude, which can\'t reset its usage, and Codex\'s account with 2 resets left,',
    () {
      late FakeAccounts accounts;
      late MachineWorld world;

      setUpAll(() async {
        accounts = await FakeAccounts.start();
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
        world = await MachineWorld.start(
          accounts: ProviderAccounts(
            reads: {
              AgentKind.claude: accounts.codex,
              AgentKind.codex: accounts.codex,
            },
          ),
          now: () => now,
        );
      });

      group('when the owner resets the usage of the agent of kind claude,', () {
        Object? refusal;
        late List<String> calls;

        setUpAll(() async {
          try {
            await world.machine.resetUsage(AgentKind.claude);
          } on AgentException catch (error) {
            refusal = error;
          }
          calls = accounts.codexCalls();
        });

        test(
          'then it is refused as invalid: Claude\'s account holds no resets.',
          () {
            expect(
              refusal,
              isA<AgentException>()
                  .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                  .having(
                    (error) => error.message,
                    'message',
                    'Claude\'s account holds no resets',
                  ),
            );
          },
        );

        test('then no account is asked to use one.', () {
          expect(
            calls,
            isNot(contains('account/rateLimitResetCredit/consume')),
          );
        });
      });
    },
  );
}
