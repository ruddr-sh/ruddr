import 'package:ruddr_flutter/src/backend/server_address.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A refused build: an error that names the define to fix.
final throwsErrorNamingRuddrServer = throwsA(
  isA<Error>().having((error) => '$error', 'text', contains('RUDDR_SERVER')),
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
      'then it has none built in (phone-net/p1 A).', () {
    final address = serverAddress(
      defined: '',
      platform: TargetPlatform.android,
      debug: false,
    );

    expect(address, isNull);
  });

  test(
    "Given an iPhone's debug build with no server define, "
    'when its server address is resolved, '
    "then it has none built in, as the simulator's localhost is the Mac's own (S548).",
    () {
      final address = serverAddress(
        defined: '',
        platform: TargetPlatform.iOS,
        debug: true,
      );

      expect(address, isNull);
    },
  );

  test("Given an iPhone's release build with no server define, "
      'when its server address is resolved, '
      'then it has none built in (S548).', () {
    final address = serverAddress(
      defined: '',
      platform: TargetPlatform.iOS,
      debug: false,
    );

    expect(address, isNull);
  });

  test("Given an iPhone's release build with an HTTP tailnet server define, "
      'when its server address is resolved, '
      'then it selects the defined server (S548).', () {
    final address = serverAddress(
      defined: 'http://pc.tailnet.ts.net:8740/',
      platform: TargetPlatform.iOS,
      debug: false,
    );

    expect(address, Uri.parse('http://pc.tailnet.ts.net:8740/'));
  });

  test("Given an iPhone's debug build with an HTTP loopback server define, "
      'when its server address is resolved, '
      'then it refuses with an error that names RUDDR_SERVER (S548).', () {
    expect(
      () => serverAddress(
        defined: 'http://127.0.0.1:41917/',
        platform: TargetPlatform.iOS,
        debug: true,
      ),
      throwsErrorNamingRuddrServer,
    );
  });

  test(
    "Given an iPhone's debug build with an HTTP define at Android's emulator gateway, "
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER (S548).',
    () {
      expect(
        () => serverAddress(
          defined: 'http://10.0.2.2:41917/',
          platform: TargetPlatform.iOS,
          debug: true,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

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
      'then it refuses with an error that names RUDDR_SERVER.', () {
    expect(
      () => serverAddress(
        defined: 'http://127.0.0.1:41917/',
        platform: TargetPlatform.android,
        debug: true,
      ),
      throwsErrorNamingRuddrServer,
    );
  });

  test('Given an Android debug build with an HTTP tailnet server define, '
      'when its server address is resolved, '
      'then it selects the defined server.', () {
    final address = serverAddress(
      defined: 'http://pc.tailnet.ts.net:8740/',
      platform: TargetPlatform.android,
      debug: true,
    );

    expect(address, Uri.parse('http://pc.tailnet.ts.net:8740/'));
  });

  test('Given an Android release build with an HTTP tailnet server define, '
      'when its server address is resolved, '
      'then it selects the defined server.', () {
    final address = serverAddress(
      defined: 'http://pc.tailnet.ts.net:8740/',
      platform: TargetPlatform.android,
      debug: false,
    );

    expect(address, Uri.parse('http://pc.tailnet.ts.net:8740/'));
  });

  test(
    'Given an Android release build naming an HTTP tailnet server in uppercase, '
    'when its server address is resolved, '
    'then it selects the same host in lowercase.',
    () {
      final address = serverAddress(
        defined: 'HTTP://PC.TAILNET.TS.NET:8740/',
        platform: TargetPlatform.android,
        debug: false,
      );

      expect(address.toString(), 'http://pc.tailnet.ts.net:8740/');
    },
  );

  test(
    'Given an Android release build naming an HTTP tailnet server on a scratch port, '
    'when its server address is resolved, '
    'then it preserves the defined port.',
    () {
      final address = serverAddress(
        defined: 'http://pc.tailnet.ts.net:41917/',
        platform: TargetPlatform.android,
        debug: false,
      );

      expect(address.toString(), 'http://pc.tailnet.ts.net:41917/');
    },
  );

  test(
    'Given an Android release build naming an HTTP tailnet server without a port, '
    'when its server address is resolved, '
    'then it keeps the HTTP default port.',
    () {
      final address = serverAddress(
        defined: 'http://pc.tailnet.ts.net/',
        platform: TargetPlatform.android,
        debug: false,
      );

      expect(address?.host, 'pc.tailnet.ts.net');
      expect(address?.port, 80);
    },
  );

  test('Given an Android release build naming an HTTP host under evilts.net, '
      'when its server address is resolved, '
      'then it refuses with an error that names RUDDR_SERVER.', () {
    expect(
      () => serverAddress(
        defined: 'http://pc.tailnet.evilts.net:8740/',
        platform: TargetPlatform.android,
        debug: false,
      ),
      throwsErrorNamingRuddrServer,
    );
  });

  test(
    'Given an Android release build naming the bare ts.net domain over HTTP, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://ts.net:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming a tailnet IPv4 literal over HTTP, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://100.64.0.1:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming a tailnet IPv6 literal over HTTP, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://[fd7a:115c:a1e0::1]:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming an HTTP IPv6 literal whose zone ends in .ts.net, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://[fe80::1%25probe.ts.net]:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming an external HTTP host with a tailnet name in userinfo, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://pc.tailnet.ts.net@outside.example:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming an HTTP tailnet host with an external name in userinfo, '
    'when its server address is resolved, '
    'then it selects the tailnet host and preserves the userinfo.',
    () {
      final address = serverAddress(
        defined: 'http://outside.example@pc.tailnet.ts.net:8740/',
        platform: TargetPlatform.android,
        debug: false,
      );

      expect(address?.host, 'pc.tailnet.ts.net');
      expect(address?.userInfo, 'outside.example');
      expect(address?.port, 8740);
    },
  );

  test(
    'Given an Android release build naming an external HTTP host with a tailnet name in its path, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://outside.example:8740/pc.tailnet.ts.net',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming an HTTP host with a Cyrillic s in the ts.net suffix, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://pc.tailnet.t\u0455.net:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build naming an HTTP tailnet host with an escaped dot, '
    'when its server address is resolved, '
    'then it selects the decoded tailnet host.',
    () {
      final address = serverAddress(
        defined: 'http://pc.tailnet%2Ets.net:8740/',
        platform: TargetPlatform.android,
        debug: false,
      );

      expect(address.toString(), 'http://pc.tailnet.ts.net:8740/');
    },
  );

  test(
    'Given an Android release build with an HTTP server define on a host that starts like a tailnet one but lies outside ts.net, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://pc.tailnet.ts.net.example.com:8740/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
      );
    },
  );

  test(
    'Given an Android release build with an HTTP emulator server define on a scratch port, '
    'when its server address is resolved, '
    'then it refuses with an error that names RUDDR_SERVER.',
    () {
      expect(
        () => serverAddress(
          defined: 'http://10.0.2.2:41917/',
          platform: TargetPlatform.android,
          debug: false,
        ),
        throwsErrorNamingRuddrServer,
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

  test(
    'Given a macOS release build with no server define, '
    'when its server address is resolved, '
    'then it selects the server on the same Mac, localhost on port 8740.',
    () {
      final address = serverAddress(
        defined: '',
        platform: TargetPlatform.macOS,
        debug: false,
      );

      expect(address, Uri.parse('http://localhost:8740/'));
    },
  );

  test('Given a macOS release build with an HTTP tailnet server define, '
      'when its server address is resolved, '
      'then it keeps that address, over plain HTTP.', () {
    final address = serverAddress(
      defined: 'http://pc.tailnet.ts.net:8740/',
      platform: TargetPlatform.macOS,
      debug: false,
    );

    expect(address, Uri.parse('http://pc.tailnet.ts.net:8740/'));
  });
}
