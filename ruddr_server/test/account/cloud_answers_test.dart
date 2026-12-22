import 'dart:convert';
import 'dart:io';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:test/test.dart';

import 'support/stand_in_cloud.dart';

/// The account's calls of Ruddr's cloud across Serverpod's versions (S550):
/// the cloud's server runs a Serverpod of its own, which may lag the
/// server's, and the account reads nothing once the cloud's answers stop
/// decoding. Its answers are a Serverpod 4.1.1 server's, as
/// `fixtures/cloud_answers.json` holds them: `support/make_cloud_answers.dart`
/// writes them, run on the cloud workspace's packages, and says how.
void main() {
  group(
    'Given Ruddr\'s cloud answering each call the server\'s account makes as its Serverpod 4.1.1 server wrote those answers, '
    'and its values made up (fixtures/cloud_answers.json),',
    () {
      late Map<String, dynamic> file;
      late StandInCloud standIn;

      setUpAll(() async {
        file = await answersFile();
        standIn = await StandInCloud.start(
          now: () => DateTime.utc(2026, 12, 10, 9),
        );
        standIn.written = writtenIn(file, 'answers');
      });

      group('when the server\'s cloud client makes each of those calls,', () {
        late cloud.MachineSignInStarted started;
        late cloud.MachineSignInCollected? collected;
        late cloud.MachineHolding? holding;
        late cloud.MachinePlan? plan;
        late cloud.PushAnswer push;
        late bool ticketTaken;
        late String siteLink;
        late List<String> ended;

        setUpAll(() async {
          final client = cloud.Client(standIn.address);
          addTearDown(client.close);
          started = await client.machineSignIn.start(
            machineId: 'a-machine-id',
            name: 'studio',
          );
          collected = await client.machineSignIn.collect(
            secret: 'a-sign-in-secret',
          );
          const credential = 'a-machine-credential';
          holding = await client.machine.holding(credential: credential);
          plan = await client.machine.plan(credential: credential);
          push = await client.machine.push(
            credential: credential,
            token: 'a-phone-token',
            note: 'a-sealed-note',
          );
          ticketTaken = await client.machine.setPairingTicket(
            credential: credential,
            ticket: 'a-pairing-ticket',
          );
          siteLink = await client.machine.siteLink(
            credential: credential,
            page: cloud.SiteLinkPage.account,
          );
          ended = [];
          await client.machine.signOut(credential: credential);
          ended.add('signOut');
          await client.machine.setKeys(
            credential: credential,
            server: 'a' * 64,
            phones: const [],
          );
          ended.add('setKeys');
          await client.machine.setHomeRelay(
            credential: credential,
            url: 'https://relay.example/',
          );
          ended.add('setHomeRelay');
        });

        test('then the answers are the ones Serverpod 4.1.1 wrote.', () {
          expect(file['writtenBy'], 'serverpod_serialization 4.1.1');
        });

        test(
          'then a sign-in\'s start reads its link, its secret and its end, at 09:15.',
          () {
            expect(
              [started.link, started.secret, started.endsAt],
              [
                'https://ruddr.sh/sign-in#a-sign-in-token',
                'a-sign-in-secret',
                DateTime.utc(2026, 12, 10, 9, 15),
              ],
            );
          },
        );

        test(
          'then its collect reads it finished, with its credential and its account.',
          () {
            expect(
              [
                collected?.finished,
                collected?.credential,
                '${collected?.account}',
              ],
              [
                true,
                'a-machine-credential',
                '0b9d2c4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e',
              ],
            );
          },
        );

        test(
          'then what the account holds reads Anywhere, for you@example.com, until 2026-12-24 at 09:00.',
          () {
            expect(
              [holding?.plan, holding?.email, holding?.until],
              [
                cloud.MachinePlanName.anywhere,
                'you@example.com',
                DateTime.utc(2026, 12, 24, 9),
              ],
            );
          },
        );

        test(
          'then the plan reads Anywhere, yearly through Paddle, active until 2027-12-10, its next charge of 96.00 USD that day, on a Visa ending 4242.',
          () {
            expect(
              [
                plan?.plan,
                plan?.cycle,
                plan?.through,
                plan?.status,
                plan?.until,
                plan?.nextCharge?.at,
                plan?.nextCharge?.total.amount,
                plan?.nextCharge?.total.currency,
                plan?.card?.brand,
                plan?.card?.last4,
              ],
              [
                cloud.MachinePlanName.anywhere,
                cloud.MachinePlanCycle.yearly,
                cloud.MachinePlanHolding.paddle,
                cloud.MachinePlanStatus.active,
                DateTime.utc(2027, 12, 10),
                DateTime.utc(2027, 12, 10),
                '96.00',
                'USD',
                'visa',
                '4242',
              ],
            );
          },
        );

        test('then a push reads later, in 30 seconds.', () {
          expect(
            [push.outcome, push.waitSeconds],
            [cloud.PushOutcome.later, 30],
          );
        });

        test('then the pairing ticket reads taken.', () {
          expect(ticketTaken, isTrue);
        });

        test('then the site\'s link reads the link.', () {
          expect(siteLink, 'https://ruddr.sh/account#a-site-token');
        });

        test(
          'then the sign-out, the keys and the home relay each end, with nothing to read.',
          () {
            expect(ended, ['signOut', 'setKeys', 'setHomeRelay']);
          },
        );
      });
    },
  );

  group(
    'Given Ruddr\'s cloud refusing a sign-in\'s start, what an account holds and a home relay as its Serverpod 4.1.1 server wrote those refusals, '
    'and its values made up (fixtures/cloud_answers.json),',
    () {
      late StandInCloud standIn;

      setUpAll(() async {
        standIn = await StandInCloud.start(
          now: () => DateTime.utc(2026, 12, 10, 9),
        );
        standIn.written = writtenIn(await answersFile(), 'refusals');
      });

      group('when the server\'s cloud client makes those calls,', () {
        late Object? start;
        late Object? holding;
        late Object? homeRelay;

        setUpAll(() async {
          final client = cloud.Client(standIn.address);
          addTearDown(client.close);
          const credential = 'a-machine-credential';
          start = await refusalOf(
            client.machineSignIn.start(
              machineId: 'a-machine-id',
              name: 'studio',
            ),
          );
          holding = await refusalOf(
            client.machine.holding(credential: credential),
          );
          homeRelay = await refusalOf(
            client.machine.setHomeRelay(
              credential: credential,
              url: 'https://relay.example/',
            ),
          );
        });

        test('then the start is refused for too many attempts.', () {
          expect(
            start,
            isA<cloud.MachineSignInRefused>().having(
              (refused) => refused.reason,
              'reason',
              cloud.MachineSignInRefusal.tooManyAttempts,
            ),
          );
        });

        test(
          'then what the account holds is refused as a credential not this machine\'s, in the cloud\'s words.',
          () {
            expect(
              holding,
              isA<cloud.MachineCredentialRefused>().having(
                (refused) => refused.message,
                'message',
                'That credential isn\'t this machine\'s any more.',
              ),
            );
          },
        );

        test('then the home relay is refused, in the cloud\'s words.', () {
          expect(
            homeRelay,
            isA<cloud.HomeRelayRefused>().having(
              (refused) => refused.message,
              'message',
              'That relay isn\'t one of n0\'s.',
            ),
          );
        });
      });
    },
  );
}

/// `fixtures/cloud_answers.json`, as `support/make_cloud_answers.dart`
/// wrote it (mechanics only).
Future<Map<String, dynamic>> answersFile() async =>
    jsonDecode(
          await File('test/account/fixtures/cloud_answers.json').readAsString(),
        )
        as Map<String, dynamic>;

/// The answers [file] holds under [kind], `answers` or `refusals`, by
/// their call, as the stand-in gives them back ([StandInCloud.written]).
Map<String, ({int status, String body})> writtenIn(
  Map<String, dynamic> file,
  String kind,
) => {
  for (final MapEntry(:key, :value)
      in (file[kind] as Map<String, dynamic>).entries)
    key: (status: value['status'] as int, body: value['body'] as String),
};

/// What [call] threw, the refusal the client read; null when it answered
/// (mechanics only).
Future<Object?> refusalOf(Future<Object?> call) async {
  try {
    await call;
    return null;
  } on Object catch (error) {
    return error;
  }
}
