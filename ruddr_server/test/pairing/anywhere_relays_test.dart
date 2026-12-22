import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:test/test.dart';

/// The relays Anywhere's endpoint dials (L517; anywhere.md, *The relays*):
/// Ruddr's three by name from the start (anywhere/p4 B), unless the
/// server's environment names its own, as a test's server names none.
void main() {
  test(
    "Given a server's environment that names no relays of its own, "
    'when its endpoint\'s relays are read, '
    "then they're Ruddr's three, the US's, São Paulo's and Europe's (anywhere/p4 B).",
    () {
      final relays = AnywhereEndpoint.relaysIn({'HOME': '/home/atlas'});

      expect(relays, [
        'https://relay-us.ruddr.sh/',
        'https://relay-br.ruddr.sh/',
        'https://relay-eu.ruddr.sh/',
      ]);
    },
  );

  test(
    "Given a server's environment whose RUDDR_ANYWHERE_RELAYS is empty, "
    'when its endpoint\'s relays are read, '
    'then there are none.',
    () {
      final relays = AnywhereEndpoint.relaysIn({'RUDDR_ANYWHERE_RELAYS': ''});

      expect(relays, isEmpty);
    },
  );

  test(
    "Given a server's environment whose RUDDR_ANYWHERE_RELAYS names two relays, a comma between them, "
    'when its endpoint\'s relays are read, '
    'then they are those two, in order.',
    () {
      final relays = AnywhereEndpoint.relaysIn({
        'RUDDR_ANYWHERE_RELAYS':
            'http://127.0.0.1:41641/, http://127.0.0.1:41642/',
      });

      expect(relays, ['http://127.0.0.1:41641/', 'http://127.0.0.1:41642/']);
    },
  );
}
