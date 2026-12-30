import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/codex/codex_usage.dart';
import 'package:ruddr_server/src/machine/usage_reading.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import 'support/given_accounts.dart';
import 'support/machine_world.dart';
import 'support/processes.dart';

/// When the first of Codex's resets expires (S363; machine.md, Codex's
/// resets: "2 available · first expires Thu 18:00"): read from its
/// account's answer, the soonest expiry of the reset credits it holds
/// available, beside their count, and sent to the app with Codex's row in
/// Providers.
void main() {
  /// Codex's account answer holding [count] resets, with [credits], each
  /// as its app server gives one, or null when it gave only the count.
  Map<String, Object?> answerWith(
    int count,
    List<Map<String, Object?>>? credits,
  ) => {
    'rateLimitResetCredits': {'availableCount': count, 'credits': credits},
  };

  /// A reset credit as Codex's app server gives one: its [status], and
  /// [expiresAt], null for one that never expires.
  Map<String, Object?> creditOf(String status, DateTime? expiresAt) => {
    'id': 'credit-made-up',
    'status': status,
    'resetType': 'codexRateLimits',
    'expiresAt': expiresAt == null ? null : secondsOf(expiresAt),
    'grantedAt': secondsOf(DateTime.utc(2026, 11, 26)),
  };

  /// [reading]'s resets and when the first expires.
  (int?, DateTime?) resetsOf(UsageReading? reading) =>
      (reading?.resetsLeft, reading?.firstResetExpiresAt);

  final at = DateTime.utc(2026, 12, 7, 9);

  test(
    'Given Codex\'s account answering 2 resets, available, one expiring Friday at 09:00 and one Thursday at 18:00, '
    'when the server reads it, '
    'then it holds 2 resets, the first expiring Thursday at 18:00.',
    () {
      final reading = CodexUsage.ofAccount(
        answerWith(2, [
          creditOf('available', DateTime.utc(2026, 12, 11, 9)),
          creditOf('available', DateTime.utc(2026, 12, 10, 18)),
        ]),
        at,
      );

      expect(resetsOf(reading), (2, DateTime.utc(2026, 12, 10, 18)));
    },
  );

  test(
    'Given Codex\'s account answering 2 resets, available, neither of which expires, '
    'when the server reads it, '
    'then it holds 2 resets, with none expiring.',
    () {
      final reading = CodexUsage.ofAccount(
        answerWith(2, [
          creditOf('available', null),
          creditOf('available', null),
        ]),
        at,
      );

      expect(resetsOf(reading), (2, null));
    },
  );

  test(
    'Given Codex\'s account answering 2 resets with their count alone, its credits null, '
    'when the server reads it, '
    'then it holds 2 resets, with none expiring.',
    () {
      final reading = CodexUsage.ofAccount(answerWith(2, null), at);

      expect(resetsOf(reading), (2, null));
    },
  );

  test(
    'Given Codex\'s account answering 1 reset, its credits one redeemed, expiring Tuesday at 08:00, and one available, expiring Thursday at 18:00, '
    'when the server reads it, '
    'then it holds 1 reset, the first expiring Thursday at 18:00.',
    () {
      final reading = CodexUsage.ofAccount(
        answerWith(1, [
          creditOf('redeemed', DateTime.utc(2026, 12, 8, 8)),
          creditOf('available', DateTime.utc(2026, 12, 10, 18)),
        ]),
        at,
      );

      expect(resetsOf(reading), (1, DateTime.utc(2026, 12, 10, 18)));
    },
  );

  test(
    'Given Codex\'s account answering 2 resets, available, one expiring past what a time holds and one Thursday at 18:00, '
    'when the server reads it, '
    'then it holds 2 resets, the first expiring Thursday at 18:00.',
    () {
      final reading = CodexUsage.ofAccount(
        answerWith(2, [
          {...creditOf('available', null), 'expiresAt': 9000000000000},
          creditOf('available', DateTime.utc(2026, 12, 10, 18)),
        ]),
        at,
      );

      expect(resetsOf(reading), (2, DateTime.utc(2026, 12, 10, 18)));
    },
  );

  group(
    'Given Codex\'s account holding 2 resets, the first expiring Thursday at 18:00, and Claude\'s with its five hours 12% used, each read at 09:00,',
    () {
      late MachineWorld world;

      setUpAll(() async {
        world = await MachineWorld.start(
          accounts: GivenAccounts(
            claude: [
              fiveHoursWindow(
                used: 12,
                resetsAt: DateTime.utc(2026, 12, 7, 11),
              ),
            ],
            codexResets: 2,
            codexResetExpiresAt: DateTime.utc(2026, 12, 10, 18),
            at: () => at,
          ),
          now: () => at,
        );
      });

      group('when Providers opens, and the app reads it off the wire,', () {
        late List<(wire.AgentKind?, int?, DateTime?)> providers;

        setUpAll(() async {
          await world.machine.readProviders();
          providers = [
            for (final provider in onTheWire(
              await untilDone(world.machine.watch().first, 'the machine read'),
            ).providers!)
              (
                provider.vendor,
                provider.resetsLeft,
                provider.firstResetExpiresAt,
              ),
          ];
        });

        test(
          'then Codex\'s row holds 2 resets, the first expiring Thursday at 18:00, and Claude\'s neither.',
          () {
            expect(
              providers,
              unorderedEquals([
                (wire.AgentKind.claude, null, null),
                (wire.AgentKind.codex, 2, DateTime.utc(2026, 12, 10, 18)),
              ]),
            );
          },
        );
      });
    },
  );
}
