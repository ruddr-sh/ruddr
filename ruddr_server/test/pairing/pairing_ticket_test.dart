import 'dart:async';

import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    show MachinePlanName;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pairing/anywhere_record.dart';
import 'package:ruddr_server/src/pairing/pairing.dart';
import 'package:serverpod/serverpod.dart' show UuidValue;
import 'package:test/test.dart';

import '../account/support/account_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/shown_code.dart';

/// The pairing ticket a code's QR carries (S480; anywhere.md, How the two
/// meet): the machine's account against a stand-in cloud on a clock the
/// test moves (AccountWorld), and the pairing on the test's database,
/// sending a ticket with each code through the account.
void main() {
  final account = UuidValue.fromString(
    '0b8f6c2e-3d1a-4c5e-9f7a-2e4b6d8c0a13',
  );

  withServerpod('Pairing tickets', (sessionBuilder, endpoints) {
    /// A world whose machine is signed in, its account holding [holding]
    /// as the browser finishes it.
    Future<AccountWorld> signedIn({required MachinePlanName? holding}) async {
      final world = await AccountWorld.make(
        machineId: '5d41402abc4b2a76b9719d911017c592',
      );
      await world.serverStarts();
      world.cloud.holding = holding;
      world.appWatches(world.account.watch());
      await world.signsIn(
        () => world.account.signIn(),
        credential: 'credential-of-devbox',
        account: account,
      );
      return world;
    }

    /// The pairing on the test's database, sending a ticket with each code
    /// through [world]'s account.
    Pairing pairingFor(AccountWorld world) => Pairing(
      withSession: <T>(action) => action(sessionBuilder.build()),
    )..ticket = world.account.sendPairingTicket;

    group(
      'Given the machine signed in, its account holding Anywhere, and the pairing sending a ticket with each code,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          pairing = pairingFor(world);
        });

        test(
          'when your app makes a code, '
          'then its QR carries the ticket ruddr.sh took.',
          () async {
            final qr = await codeShown(pairing);

            expect(world.cloud.tickets, [
              (ticket: qr.ticket ?? 'none', took: true),
            ]);
          },
        );

        test(
          'when your app makes a code, then a second, '
          'then the second\'s QR carries the ticket ruddr.sh holds last, another than the first\'s.',
          () async {
            final first = await codeShown(pairing);
            final second = await codeShown(pairing);

            expect(
              (world.cloud.tickets.last.ticket, second.ticket == first.ticket),
              (second.ticket, false),
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, its account holding Anywhere as ruddr.sh last said, and holding nothing there since, and the pairing sending a ticket with each code,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          world.cloud.holding = null;
          pairing = pairingFor(world);
        });

        test(
          'when your app makes a code, '
          'then its QR carries no ticket, as ruddr.sh took none.',
          () async {
            final qr = await codeShown(pairing);

            expect(
              [qr.ticket, for (final sent in world.cloud.tickets) sent.took],
              [null, false],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, its account holding Anywhere, ruddr.sh failing to take tickets, and the pairing sending a ticket with each code,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: MachinePlanName.anywhere);
          world.cloud.failing.add('machine.setPairingTicket');
          pairing = pairingFor(world);
        });

        test(
          'when your app makes a code, '
          'then its QR carries no ticket, ruddr.sh asked for one and failing.',
          () async {
            final qr = await codeShown(pairing);

            expect(
              [
                qr.ticket,
                ...world.cloud.calls.where(
                  (call) => call == 'machine.setPairingTicket',
                ),
              ],
              [null, 'machine.setPairingTicket'],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, its account holding nothing, and the pairing sending a ticket with each code,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: null);
          pairing = pairingFor(world);
        });

        test(
          'when your app makes a code, '
          'then its QR carries no ticket, and ruddr.sh is sent none.',
          () async {
            final qr = await codeShown(pairing);

            expect(
              [qr.ticket, world.cloud.calls],
              [null, isNot(contains('machine.setPairingTicket'))],
            );
          },
        );
      },
    );

    group(
      'Given the machine signed in, its account holding nothing, '
      'and ruddr.sh holding back the keys Anywhere\'s record told it, the pairing sending a ticket with each code,',
      () {
        late AccountWorld world;
        late Pairing pairing;

        setUp(() async {
          world = await signedIn(holding: null);
          final held = world.cloud.keysHeld = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          final record =
              AnywhereRecord(
                account: world.account,
                server: endpointIdOf(List.filled(32, 0x5e)),
                phones: () async => const [],
              )..follow(
                accountWatch: world.account.watch(),
                pairings: const Stream.empty(),
              );
          addTearDown(record.close);
          await until(
            () => world.cloud.keysAsked.isNotEmpty,
            what: 'the record to tell ruddr.sh the keys',
          );
          pairing = pairingFor(world);
        });

        test(
          'when your app makes a code, '
          'then it comes with no ticket while ruddr.sh still holds the keys back, its call of them not yet ended, as one on your Wi-Fi never waits on ruddr.sh.',
          () async {
            final qr = await untilDone(codeShown(pairing), 'the code');
            final saidAsItCame = [...world.said];

            expect(
              [
                qr.ticket,
                [
                  for (final line in saidAsItCame)
                    if (line.contains('its keys')) line,
                ],
                world.cloud.calls,
              ],
              [null, isEmpty, isNot(contains('machine.setPairingTicket'))],
            );
          },
        );
      },
    );

    group(
      'Given a paired app\'s Pair a phone panel open, its code\'s ticket asked of ruddr.sh, which holds its answer back,',
      () {
        late Pairing pairing;
        late Completer<String?> ticket;
        late StreamSubscription<PhonePairingEvent> panel;
        final unpaired = endpointIdOf(List.filled(32, 0xc3));

        setUp(() async {
          final asked = Completer<void>();
          ticket = Completer<String?>();
          pairing =
              Pairing(
                  withSession: <T>(action) => action(sessionBuilder.build()),
                )
                ..ticket = () {
                  if (!asked.isCompleted) asked.complete();
                  return ticket.future;
                };
          addTearDown(() {
            if (!ticket.isCompleted) ticket.complete(null);
          });
          panel = pairing.pairPhone().listen((_) {});
          await untilDone(asked.future, 'the code\'s ticket to be asked');
        });

        group('when you close the panel, as with Esc,', () {
          late bool admitted;
          late Future<void> closed;

          setUp(() async {
            closed = panel.cancel();
            admitted = await pairing.admitsOnAnywhere(unpaired);
          });

          test(
            'then no code lets an unpaired phone through Anywhere.',
            () {
              expect(admitted, isFalse);
            },
          );

          test(
            'and ruddr.sh answers the ticket, '
            'then still no code lets an unpaired phone through, and the panel closes.',
            () async {
              ticket.complete('AAAAAAAAAAAAAAAAAAAAAA');
              await untilDone(closed, 'the panel to close');

              expect(await pairing.admitsOnAnywhere(unpaired), isFalse);
            },
          );
        });
      },
    );
  });
}
