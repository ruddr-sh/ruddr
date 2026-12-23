import 'dart:io';

import 'package:ruddr_server/src/grok/grok_sdk.dart';

/// Fetches Cursor's SDK, which Grok's reader runs on, from npm, as the
/// server does for the machine it runs on (GrokSdk, S575), for what runs
/// the reader from this checkout: its tests, the CI's and the live tools.
/// It goes in your caches, once for each lock, and one already there is
/// left as it is; the server's own is in its data folder, and no build of
/// Ruddr holds either.
///
/// ```sh
/// dart run tool/grok_sdk.dart
/// dart run tool/grok_sdk.dart --lock <package-lock.json> --into <folder>
/// ```
///
/// It prints the folder the SDK is in, and exits 1 saying why when it
/// didn't come.
Future<void> main(List<String> args) async {
  final GrokSdk sdk;
  switch (args) {
    case []:
      sdk = GrokSdk.inCaches(log: stderr.writeln);
    case ['--lock', final lock, '--into', final into]:
      sdk = GrokSdk(lock: lock, folder: into, log: stderr.writeln);
    default:
      stderr.writeln('grok_sdk.dart [--lock <file> --into <folder>]');
      exitCode = 64;
      return;
  }
  try {
    stdout.writeln(await sdk.get());
  } on GrokSdkException {
    // Its log said why.
    exitCode = 1;
  } finally {
    await sdk.close();
  }
}
