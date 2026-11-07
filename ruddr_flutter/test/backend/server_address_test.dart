import 'package:command_flutter/src/backend/server_address.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A refused build: an error that names the define to fix.
final throwsErrorNamingCommandServer = throwsA(
  isA<Error>().having((error) => '$error', 'text', contains('COMMAND_SERVER')),
);

void main() {
  test('Given an Android debug build with no server define, '
      'when its server address is resolved, '
      'then it selects the emulator gateway on port 8740.', () {
    final address = serverAddress(
      defined: '',
      platform: TargetPlatform.android,
      debug: true,
    );

    expect(address, Uri.parse('http://10.0.2.2:8740/'));
  });

  test('Given an Android release build with no server define, '
      'when its server address is resolved, '
      'then it refuses with an error that names COMMAND_SERVER.', () {
    expect(
      () => serverAddress(
        defined: '',
        platform: TargetPlatform.android,
        debug: false,
      ),
      throwsErrorNamingCommandServer,
    );
  });

  test('Given a Windows debug build with no server define, '
      'when its server address is resolved, '
      'then it selects localhost on port 8740.', () {
    final address = serverAddress(
      defined: '',
      platform: TargetPlatform.windows,
      debug: true,
    );

    expect(address, Uri.parse('http://localhost:8740/'));
  });

  test('Given a Windows release build with no server define, '
      'when its server address is resolved, '
      'then it selects localhost on port 8740.', () {
    final address = serverAddress(
      defined: '',
      platform: TargetPlatform.windows,
      debug: false,
    );

    expect(address, Uri.parse('http://localhost:8740/'));
  });

  test('Given an Android debug build with an HTTPS tailnet server define, '
      'when its server address is resolved, '
      'then it selects the defined server.', () {
    final address = serverAddress(
      defined: 'https://pc.tailnet.ts.net/',
      platform: TargetPlatform.android,
      debug: true,
    );

    expect(address, Uri.parse('https://pc.tailnet.ts.net/'));
  });

  test('Given an Android release build with an HTTPS tailnet server define, '
      'when its server address is resolved, '
      'then it selects the defined server.', () {
    final address = serverAddress(
      defined: 'https://pc.tailnet.ts.net/',
      platform: TargetPlatform.android,
      debug: false,
    );

    expect(address, Uri.parse('https://pc.tailnet.ts.net/'));
  });

  test(
    'Given an Android debug build with an HTTP emulator server define on a scratch port, '
    'when its server address is resolved, '
    'then it preserves the defined port.',
    () {
      final address = serverAddress(
        defined: 'http://10.0.2.2:41917/',
        platform: TargetPlatform.android,
        debug: true,
      );

      expect(address, Uri.parse('http://10.0.2.2:41917/'));
    },
  );

  test('Given an Android debug build with an HTTP loopback server define, '
      'when its server address is resolved, '
      'then it refuses with an error that names COMMAND_SERVER.', () {
    expect(
      () => serverAddress(
        defined: 'http://127.0.0.1:41917/',
        platform: TargetPlatform.android,
        debug: true,
      ),
      throwsErrorNamingCommandServer,
    );
  });

  test('Given an Android release build with an HTTP tailnet server define, '
      'when its server address is resolved, '
      'then it refuses with an error that names COMMAND_SERVER.', () {
    expect(
      () => serverAddress(
        defined: 'http://pc.tailnet.ts.net/',
        platform: TargetPlatform.android,
        debug: false,
      ),
      throwsErrorNamingCommandServer,
    );
  });

  test(
    'Given an Android release build with an HTTP emulator server define on a scratch port, '
    'when its server address is resolved, '
    'then it refuses with an error that names COMMAND_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://10.0.2.2:41917/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingCommandServer,
      );
    },
  );

  test(
    'Given a Windows release build with an HTTP localhost server define on a scratch port, '
    'when its server address is resolved, '
    'then it preserves the defined port.',
    () {
      final address = serverAddress(
        defined: 'http://localhost:41917/',
        platform: TargetPlatform.windows,
        debug: false,
      );

      expect(address, Uri.parse('http://localhost:41917/'));
    },
  );
}
