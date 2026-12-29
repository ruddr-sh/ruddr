import 'dart:async';

import '../agents/owner_voice.dart';

/// The restart a Mac app newer than its server asks for, once as it starts
/// (S309; run-anywhere/p1 A; startup.md, *A server restart is invisible
/// unless it fails*). An update replaces the app whole, the server inside
/// it too, while the server started from the app before goes on running
/// the binary it started from.
///
/// The server the app carries (CarriedServer), whose LaunchAgent starts it
/// again when it ends in failure, stops as a planned stop does ([stop]:
/// its watches told it's restarting, S301), then ends with [exitCode], so
/// launchd starts it again from the app's binary. Any other server, whose
/// binary isn't the app's, keeps running.
///
/// Any server restarts so by itself ([now]) once your PC's disk is back,
/// where it opened its database while that disk could only be read (S749).
final class AppRestart {
  AppRestart({required this.carried, required this.stop, required this.exit});

  /// What the server ends with: EX_TEMPFAIL, no success, which the
  /// LaunchAgent's KeepAlive (SuccessfulExit false) and systemd's unit
  /// (Restart=on-failure) start again.
  static const exitCode = 75;

  /// Whether the server is the one the app carries.
  final bool carried;

  /// Stops the server as a planned stop does, the process left running.
  final Future<void> Function() stop;

  /// Ends the process with its code.
  final Future<void> Function(int code) exit;

  /// Whether the restart was asked for already.
  var _asked = false;

  /// Asks for the restart. Returns whether the server restarts: it stops
  /// once the ask has its reply, as work a call in your voice hands on does
  /// ([OwnerVoice.afterReply]), and a later ask while it stops adds
  /// nothing.
  bool ask() {
    if (!carried) return false;
    if (_asked) return true;
    _asked = true;
    unawaited(OwnerVoice.afterReply(_restart));
    return true;
  }

  /// Restarts the server now, whichever it is, unless it restarts already.
  Future<void> now() async {
    if (_asked) return;
    _asked = true;
    await _restart();
  }

  Future<void> _restart() async {
    try {
      await stop();
    } finally {
      await exit(exitCode);
    }
  }
}
