@Tags(['server'])
library;

import 'dart:io' show File;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart' show callsAskedAgain;

// What the app asks again by itself (A638) is named by hand, so it is held to
// the server's calls, as its client is generated from them. That client is
// outside the app's part (tool/ci/parts.txt), as the server's units often
// change it alone: each night runs this, with the tests that start a
// server.

void main() {
  test("Given the calls that ask again by themselves, and the server's, "
      'when the two are read side by side, '
      "then each is one of the server's.", () {
    final servers = {
      for (final call
          in RegExp(
            r"callServerEndpoint<.*>\(\s*'(\w+)',\s*'(\w+)'",
          ).allMatches(
            File(
              '../ruddr_client/lib/src/protocol/client.dart',
            ).readAsStringSync(),
          ))
        '${call[1]}.${call[2]}',
    };

    expect(callsAskedAgain.difference(servers), <String>{});
  });
}
