import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

/// Writes `test/account/fixtures/cloud_answers.json` (S550): what Ruddr's
/// cloud writes for each call the server's account makes of it, and for
/// each refusal the account reads, as the cloud's Serverpod writes them,
/// made-up values each. Its server writes a result with
/// `SerializationManager.encodeForProtocolToUtf8`, 200, and a refusal with
/// `encodeWithTypeForProtocol`, 400 (serverpod 4.1.1,
/// lib/src/server/server.dart).
///
/// Run on the cloud workspace's packages, whose Serverpod is its server's,
/// from ruddr_server, once `dart pub get` has fetched them there:
///
///     dart --packages=../ruddr_cloud/.dart_tool/package_config.json \
///       test/account/support/make_cloud_answers.dart
///
/// The file names the serverpod_serialization that wrote it, the version
/// the account's test reads it as.
Future<void> main() async {
  final protocol = cloud.Protocol();
  ({int status, String body}) answer(Object? result) => (
    status: 200,
    body: utf8.decode(
      cloud.SerializationManager.encodeForProtocolToUtf8(result),
    ),
  );
  ({int status, String body}) refusal(cloud.SerializableException refused) =>
      (status: 400, body: protocol.encodeWithTypeForProtocol(refused));

  final answers = {
    'machineSignIn.start': answer(
      cloud.MachineSignInStarted(
        link: 'https://ruddr.sh/sign-in#a-sign-in-token',
        secret: 'a-sign-in-secret',
        endsAt: DateTime.utc(2026, 12, 10, 9, 15),
      ),
    ),
    'machineSignIn.collect': answer(
      cloud.MachineSignInCollected(
        finished: true,
        credential: 'a-machine-credential',
        account: cloud.UuidValue.fromString(
          '0b9d2c4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e',
        ),
        pass: 'a.signed.pass',
      ),
    ),
    'machine.renewPass': answer('a.renewed.pass'),
    'machine.signOut': answer(null),
    'machine.plan': answer(
      cloud.MachinePlan(
        plan: cloud.MachinePlanName.anywhere,
        cycle: cloud.MachinePlanCycle.yearly,
        through: cloud.MachinePlanHolding.paddle,
        status: cloud.MachinePlanStatus.active,
        until: DateTime.utc(2027, 12, 10),
        nextCharge: cloud.NextCharge(
          at: DateTime.utc(2027, 12, 10),
          total: cloud.Money(amount: '96.00', currency: 'USD'),
        ),
        card: cloud.PaymentCard(
          brand: 'visa',
          last4: '4242',
          expiryMonth: 12,
          expiryYear: 2028,
        ),
      ),
    ),
    'machine.push': answer(
      cloud.PushAnswer(outcome: cloud.PushOutcome.later, waitSeconds: 30),
    ),
    'machine.setKeys': answer(null),
    'machine.setHomeRelay': answer(null),
    'machine.setPairingTicket': answer(true),
    'machine.siteLink': answer('https://ruddr.sh/account#a-site-token'),
  };
  final refusals = {
    'machineSignIn.start': refusal(
      cloud.MachineSignInRefused(
        reason: cloud.MachineSignInRefusal.tooManyAttempts,
      ),
    ),
    'machine.renewPass': refusal(
      cloud.MachineCredentialRefused(
        message: 'That credential isn\'t this machine\'s any more.',
      ),
    ),
    'machine.setHomeRelay': refusal(
      cloud.HomeRelayRefused(message: 'That relay isn\'t one of n0\'s.'),
    ),
  };

  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:serverpod_serialization/serverpod_serialization.dart'),
  );
  final version = RegExp(
    r'/serverpod_serialization-([^/]+)/',
  ).firstMatch('$library')?.group(1);
  Map<String, Object> each(Map<String, ({int status, String body})> of) => {
    for (final MapEntry(:key, :value) in of.entries)
      key: {'status': value.status, 'body': value.body},
  };
  await File('test/account/fixtures/cloud_answers.json').writeAsString(
    '${const JsonEncoder.withIndent('  ').convert({
      'writtenBy': 'serverpod_serialization $version',
      'answers': each(answers),
      'refusals': each(refusals),
    })}\n',
  );
}
