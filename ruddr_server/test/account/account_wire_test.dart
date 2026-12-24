import 'dart:convert';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;
import 'package:ruddr_server/src/generated/protocol.dart' as server;
import 'package:test/test.dart';

/// The account as the app reads it (S418): its plan is a raw word, so an app
/// reads a plan the cloud adds after it was built, and the rest with it (SPEC
/// §12.1; S418 answer 1). The plan its account holds (S419) goes from the
/// cloud's client, through the server's protocol, to the app's, as the
/// cloud's own model, whose plan reads unknown for one this Ruddr doesn't
/// know.
void main() {
  test(
    'Given the app\'s client, built before Ruddr\'s cloud sold a plan named team, '
    'when it reads a signed-in account on that plan, '
    'then it reads it signed in, on that word.',
    () {
      final account =
          Protocol().decodeWithType(
                jsonEncode({
                  'className': 'RuddrAccount',
                  'data': {'stage': 'signedIn', 'plan': 'team'},
                }),
              )
              as RuddrAccount;

      expect(
        [account.stage, account.plan],
        [RuddrAccountStage.signedIn, 'team'],
      );
    },
  );

  test(
    'Given Ruddr\'s cloud answering the plan of an account on a plan named team, one this Ruddr doesn\'t know, monthly by subscription, past due, '
    'when the server reads it, and the app reads what the server sends of it, '
    'then the app reads no known plan, monthly by subscription, past due.',
    () {
      final fromCloud = cloud.Protocol().deserialize<cloud.MachinePlan>(
        jsonDecode(
          jsonEncode({
            'plan': 'team',
            'cycle': 'monthly',
            'through': 'subscription',
            'status': 'pastDue',
          }),
        ),
      );
      final sent = server.Protocol().encodeWithTypeForProtocol(
        server.RuddrAccount(
          stage: server.RuddrAccountStage.signedIn,
          planHeld: fromCloud,
        ),
      );

      final held = (Protocol().decodeWithType(sent) as RuddrAccount).planHeld;
      expect(
        [held?.plan, held?.cycle, held?.through, held?.status],
        [
          MachinePlanName.unknown,
          MachinePlanCycle.monthly,
          MachinePlanHolding.subscription,
          MachinePlanStatus.pastDue,
        ],
      );
    },
  );
}
