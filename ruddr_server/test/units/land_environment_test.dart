import 'dart:io';

import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// A land's checks never see the server running (S267; platform.md, What
/// every machine needs): its runner starts from the server's environment
/// without the full paths an agent's launch is given, `RUDDR_SERVER`,
/// `RUDDR_CLI` and `RUDDR_HC`. Its home is a scratch one, so no profile of
/// yours is read.
void main() {
  test(
    'Given a server whose own environment names RUDDR_SERVER, RUDDR_CLI and RUDDR_HC, '
    'when a land runs a script that prints the three, '
    'then the script sees none of them.',
    () async {
      final folder = (await scratchFolder()).path;

      final ran =
          await Landing(
            serverEnvironment: {
              ...Platform.environment,
              'HOME': folder,
              'RUDDR_SERVER': 'http://localhost:8741/',
              'RUDDR_CLI': '/home/you/.local/bin/ruddr',
              'RUDDR_HC': '/home/you/.local/bin/hc',
            },
          ).run(
            folder,
            r'printf "%s|%s|%s\n" "${RUDDR_SERVER-none}" "${RUDDR_CLI-none}" "${RUDDR_HC-none}"',
            [],
          );

      expect((ran.exit, ran.tail), (0, 'none|none|none'));
    },
  );
}
