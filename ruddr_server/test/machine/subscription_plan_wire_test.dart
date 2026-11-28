import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// A subscription's plan on the wire (S222; SPEC §12.1): a plan a newer
/// server names decodes as unknown, so the rest of Providers still reads.
void main() {
  test(
    'Given Providers\' row of Second from a newer server, on a plan named "platinum", '
    'when the row is decoded, '
    'then its plan reads unknown, and its name as sent.',
    () {
      final row = ProviderSubscription.fromJson({
        'name': 'Second',
        'windows': <Object?>[],
        'plan': 'platinum',
      });

      expect((row.name, row.plan), ('Second', SubscriptionPlan.unknown));
    },
  );
}
