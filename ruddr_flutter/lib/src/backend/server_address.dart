import 'package:flutter/foundation.dart';

/// The server the app talks to: the one the build [defined] with
/// `--dart-define=COMMAND_SERVER=<url>`, such as `https://<host>.ts.net/` on
/// the phone (SPEC §13). Without one, a debug build on Android talks to
/// 10.0.2.2, the emulator's way to Windows' localhost, and every build but an
/// Android one to this machine's server, which Windows reaches through WSL's
/// localhost (SPEC §14).
///
/// On Android the app talks to its server over https only, but for the
/// emulator's `http://10.0.2.2` in a debug build. dart:io's sockets don't
/// follow Android's network security config, so the address is checked here:
/// a build that names any other server, or a profile or release build for
/// Android that names none, is refused with an [ArgumentError] that names
/// `COMMAND_SERVER`.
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
          'https://<host>.ts.net/',
      'COMMAND_SERVER',
    );
  }
  final address = Uri.parse(defined);
  final emulator =
      debug && address.scheme == 'http' && address.host == '10.0.2.2';
  if (address.scheme != 'https' && !emulator) {
    throw ArgumentError.value(
      defined,
      'COMMAND_SERVER',
      'an Android build talks to its server over https, and only a debug '
          'build to the emulator over http://10.0.2.2',
    );
  }
  return address;
}
