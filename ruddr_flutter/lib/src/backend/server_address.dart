import 'package:flutter/foundation.dart';

/// A DNS name under ts.net, such as `pc.tailnet.ts.net`, as [Uri.host] gives
/// it, in lowercase: labels of letters, digits and hyphens, so never an IP
/// literal or a zone.
final _tailnetName = RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+ts\.net$');

/// The server the app talks to: the one the build [defined] with
/// `--dart-define=RUDDR_SERVER=<url>`, such as `http://<host>.ts.net:8740/`
/// on the phone for now (SPEC §13, D10), or on a Mac for the server on
/// another machine on the tailnet (A123). Without one, a debug build on
/// Android talks to 10.0.2.2, the emulator's way to Windows' localhost, and
/// every build but an Android one to this machine's server, which Windows
/// reaches through WSL's localhost and a Mac on its own (SPEC §14).
///
/// Away from Android, the address is the build's as it names it, plain
/// http to a `*.ts.net` host included: dart:io's sockets aren't held to
/// macOS's App Transport Security, which the app's web view alone is.
///
/// On Android the app talks to its server over https, or over http to a
/// `*.ts.net` host on the tailnet, or to the emulator's `10.0.2.2` in a debug
/// build. dart:io's sockets don't follow Android's network security config, so
/// the address is checked here: a build that names any other server, or a
/// profile or release build for Android that names none, is refused with an
/// [ArgumentError] that names `RUDDR_SERVER`.
Uri serverAddress({
  required String defined,
  required TargetPlatform platform,
  required bool debug,
}) {
  if (platform != TargetPlatform.android) {
    return Uri.parse(defined.isEmpty ? 'http://localhost:8740/' : defined);
  }
  if (defined.isEmpty) {
    if (debug) return Uri.parse('http://10.0.2.2:8740/');
    throw ArgumentError(
      'an Android profile or release build names its server, such as '
          'http://<host>.ts.net:8740/',
      'RUDDR_SERVER',
    );
  }
  final address = Uri.parse(defined);
  final tailnet = _tailnetName.hasMatch(address.host);
  final emulator = debug && address.host == '10.0.2.2';
  if (address.scheme != 'https' &&
      !(address.scheme == 'http' && (tailnet || emulator))) {
    throw ArgumentError.value(
      defined,
      'RUDDR_SERVER',
      'an Android build talks to its server over https, or over http to a '
          '*.ts.net host, or in a debug build to the emulator\'s 10.0.2.2',
    );
  }
  return address;
}
