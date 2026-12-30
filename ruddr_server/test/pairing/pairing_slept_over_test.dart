import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Pair a phone's open panel over a sleep of the computer's (S866; phone.md,
/// On your own Wi-Fi): its code lasts five minutes by the wall's clock, so the
/// one it slept over gives way to another as it wakes.
void main() {
  withServerpod('Pair a phone over a sleep', (builder, _) {
    group(
      'Given Pair a phone\'s panel on Linux, open since 23:58 with a code that ends at 00:03,',
      () {
        late SleepingClock clock;
        late List<PhonePairingEvent> shown;

        setUp(() async {
          clock = SleepingClock.linux(DateTime.utc(2026, 11, 20, 23, 58))
            ..isTheServers();
          final pairing = Pairing(
            withSession: <T>(action) => action(builder.build()),
            now: clock.now,
          );
          shown = [];
          final panel = pairing.pairPhone().listen(shown.add);
          addTearDown(panel.cancel);
          await until(() => shown.length == 1, what: 'its first code');
        });

        test(
          'when the computer sleeps from 23:59 to 08:01, and runs a minute, '
          'then the panel shows another code, which ends five minutes after that, at 08:07 (S866).',
          () async {
            await clock.runsFor(const Duration(minutes: 1));
            await clock.sleepsFor(const Duration(hours: 8, minutes: 2));
            await clock.runsFor(const Duration(minutes: 1));
            await until(() => shown.length == 2, what: 'its next code');

            expect(
              shown.last.code?.endsAt,
              DateTime.utc(2026, 11, 21, 8, 7),
            );
          },
        );
      },
    );
  });
}
