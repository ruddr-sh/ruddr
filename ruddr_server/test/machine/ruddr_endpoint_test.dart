import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';

/// The server names itself, for an app that looks for it on this machine's
/// ports (A121): `ruddr`, so that another server on one of them is never
/// taken for it.
void main() {
  withServerpod('The server\'s name', (sessionBuilder, endpoints) {
    test('Given the server, '
        'when an app asks it who it is, '
        'then it answers ruddr.', () async {
      final name = await endpoints.ruddr.identify(sessionBuilder);

      expect(name, 'ruddr');
    });
  });
}
