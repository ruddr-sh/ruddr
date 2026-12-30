@Tags(['here'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:async';

import 'package:ruddr_client/anywhere.dart' show closedAsNotAdmitted;
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/anywhere_phones.dart';
import 'support/shown_code.dart';

/// Whom Anywhere's endpoint admits (S479; anywhere.md, How the two meet):
/// the server's own pairing, on a clock the test moves, behind the endpoint
/// in the test's own process, each stream it admits passed on to a listener
/// that echoes and counts what it takes, in the Wi-Fi listener's place.
/// Phones of the test's own dial it directly on loopback.
void main() {
  withServerpod('Anywhere\'s admission', (sessionBuilder, endpoints) {
    late DateTime now;
    late Pairing pairing;
    late EchoListener wifi;

    setUp(() async {
      now = DateTime.utc(2026, 12, 1, 9);
      pairing = Pairing(
        withSession: <T>(action) => action(sessionBuilder.build()),
        now: () => now,
      );
      wifi = await EchoListener.start();
    });

    /// The endpoint in front of [wifi], for a machine whose account
    /// holds Anywhere, admitting whom [admits] says: what a phone dials.
    Future<StringBuffer> endpointOf(
      Future<bool> Function(String endpointId) admits,
    ) async {
      final said = StringBuffer();
      await endpointFollowing(
        Stream.value(
          RuddrAccount(
            stage: RuddrAccountStage.signedIn,
            plan: MachinePlanName.anywhere.name,
            until: DateTime.utc(2026, 12, 15),
          ),
        ),
        wifiPort: wifi.port,
        admits: admits,
        relays: const [],
        said: said,
      );
      await until(
        () => '$said'.contains(anywhereBound),
        what: 'the endpoint to bind',
      );
      return said;
    }

    /// Why [connection] closed, once it has.
    Future<String> closingOf(PhoneConnection connection) =>
        untilDone(connection.closed, 'the connection to close');

    group(
      'Given no phone paired and no code made, and an endpoint no claim named,',
      () {
        late AnywherePhone stranger;

        setUp(() async {
          stranger = await AnywherePhone.make();
        });

        test(
          'when it dials Anywhere, and opens no stream, '
          'then its connection is closed as not admitted.',
          () async {
            final said = await endpointOf(pairing.admitsOnAnywhere);
            final connection = await stranger.dial(await anywhereSaid('$said'));

            expect(await closingOf(connection), contains('not admitted'));
          },
        );

        test(
          'when it dials Anywhere, and whether it\'s admitted can\'t be read, '
          'then its connection is closed otherwise than as not admitted, which a paired phone takes as its pairing\'s end.',
          () async {
            final said = await endpointOf(
              (_) async => throw StateError('the database is busy'),
            );
            final connection = await stranger.dial(await anywhereSaid('$said'));

            final closed = await closingOf(connection);

            expect(
              (
                closed.contains('admission not read'),
                closedAsNotAdmitted(closed),
              ),
              (true, false),
            );
          },
        );

        group(
          'when it dials Anywhere, and writes to a stream before its admission is answered,',
          () {
            late String closed;
            late int taken;

            setUp(() async {
              final written = Completer<void>();
              final said = await endpointOf((endpointId) async {
                await untilDone(written.future, 'the stranger to write');
                return pairing.admitsOnAnywhere(endpointId);
              });
              final connection = await stranger.dial(
                await anywhereSaid('$said'),
              );
              await connection.writes('ping');
              written.complete();
              closed = await closingOf(connection);
              taken = await wifi.taken();
            });

            test('then its connection is closed as not admitted.', () {
              expect(closed, contains('not admitted'));
            });

            test('then the Wi-Fi listener took no connection from it.', () {
              expect(taken, 0);
            });
          },
        );
      },
    );

    group(
      'Given a code your app made, no phone claiming it, and an endpoint no claim named whose stream through Anywhere was passed on while the code was live,',
      () {
        late PairingQr code;
        late StringBuffer said;
        late PhoneConnection connection;

        setUp(() async {
          code = await codeShown(pairing);
          said = await endpointOf(pairing.admitsOnAnywhere);
          connection = await (await AnywherePhone.make()).dial(
            await anywhereSaid('$said'),
          );
          await echoOf(connection.port);
        });

        group(
          'when the code\'s five minutes end, and the endpoint opens another stream on its connection,',
          () {
            late String closed;
            late int taken;

            setUp(() async {
              now = code.endsAt;
              await connection.writes('ping');
              closed = await closingOf(connection);
              taken = await wifi.taken();
            });

            test('then its connection is closed as not admitted.', () {
              expect(closed, contains('not admitted'));
            });

            test('then the Wi-Fi listener took its first stream alone.', () {
              expect(taken, 1);
            });
          },
        );

        test(
          'when the code\'s five minutes end, and another endpoint no claim named dials Anywhere, '
          'then that one\'s connection is closed as not admitted.',
          () async {
            now = code.endsAt;
            final other = await (await AnywherePhone.make()).dial(
              await anywhereSaid('$said'),
            );

            expect(await closingOf(other), contains('not admitted'));
          },
        );
      },
    );

    group(
      'Given a phone paired with its EndpointId, its stream through Anywhere passed on,',
      () {
        late PhoneConnection connection;

        setUp(() async {
          final code = await codeShown(pairing);
          final phone = await AnywherePhone.make();
          await pairing.claim(
            DevicePlatform.android,
            code: code.code,
            deviceEndpointId: phone.endpointId,
          );
          final said = await endpointOf(pairing.admitsOnAnywhere);
          connection = await phone.dial(await anywhereSaid('$said'));
          await echoOf(connection.port);
        });

        group(
          'when the pairing is reset, and the phone opens another stream on its connection,',
          () {
            late String closed;
            late int taken;

            setUp(() async {
              await pairing.reset();
              await connection.writes('ping');
              closed = await closingOf(connection);
              taken = await wifi.taken();
            });

            test('then its connection is closed as not admitted.', () {
              expect(closed, contains('not admitted'));
            });

            test('then the Wi-Fi listener took its first stream alone.', () {
              expect(taken, 1);
            });
          },
        );
      },
    );
  });
}
