// A Mac's alone (L449): Linux's hc looks in /run/user/<uid> first where no
// runtime folder is named, so a Mac's environment is a Mac's only on a Mac.
@TestOn('mac-os')
library;

import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:test/test.dart';

/// The socket the server's start of hc's core asks (S232, S277; SPEC
/// §7.1): where its gateway connects, as hc names it from the server's
/// environment, which on macOS sets no runtime folder.
void main() {
  test(
    'Given the server\'s environment on a Mac, as its LaunchAgent gives it: its home /Users/me, and no runtime folder, state folder or session, '
    'when the socket of hc\'s core is asked, '
    'then it is the default session\'s in the home\'s .local/state.',
    () {
      final start = CoreStart(
        script: 'start-core.sh',
        hc: null,
        shell: null,
        environment: const {'HOME': '/Users/me', 'PATH': '/usr/bin:/bin'},
      );

      expect(
        start.socket,
        '/Users/me/.local/state/herdr-core/default/default.sock',
      );
    },
  );
}
