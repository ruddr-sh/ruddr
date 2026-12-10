import 'dart:convert';

import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

/// The account as the app reads it (S418): its plan is the pass's raw
/// word, so an app reads a plan the cloud adds after it was built, and
/// the rest with it (SPEC §12.1; S418 answer 1).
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
}
