import 'dart:convert';
import 'dart:io';

import 'iroh.dart';

// Ruddr's server started signed in with Anywhere (A332), as the server's
// own tests start it (`signedInWithAnywhere`, `anywhereEnvironment`), which
// the app's tests can't import, mechanics only.

/// What a machine signed in keeps in its data folder: a credential and an
/// account no cloud knows, which holds Anywhere for 14 days from now; its
/// renewal far off, so the server starts signed in with it.
Map<String, String> signedInWithAnywhere() => {
  'account/account.json': jsonEncode({
    'credential': 'a-test-credential',
    'account': '00000000-0000-4000-8000-000000000001',
    'holds': {
      'plan': 'anywhere',
      'email': 'you@example.com',
      'until': DateTime.now()
          .toUtc()
          .add(const Duration(days: 14))
          .toIso8601String(),
    },
    'renewAt': '2099-01-01T00:00:00.000Z',
  }),
};

/// The environment of a server that runs Anywhere's endpoint: its Wi-Fi
/// listener on a free port, iroh's library as this machine built it, and
/// Ruddr's cloud at a port of 127.0.0.1 that nothing listens on.
Future<Map<String, String>> anywhereEnvironment() async {
  final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = closed.port;
  await closed.close();
  return {
    'RUDDR_WIFI_PORT': '0',
    'RUDDR_IROH_LIBRARY': irohLibrary(),
    'RUDDR_CLOUD': 'http://127.0.0.1:$port/',
  };
}

/// The line each bind of the server's endpoint says.
const anywhereBound = 'your phones reach this server through Anywhere as';
