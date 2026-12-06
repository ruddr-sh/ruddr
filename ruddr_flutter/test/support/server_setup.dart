import 'dart:async';

import 'package:ruddr_flutter/src/shell/server_setup.dart';

// The server's set-up as the startup tests answer it (S282), in place of
// the install.sh the app carries.

/// systemd and the carried install.sh as a test answers them: whether
/// systemd [hasUnit], the server's; each ask of it and each install, by the
/// distro, none for WSL's default or on Linux. An install waits for [held]
/// while it's set, and throws [failure] while that is set; one that ends
/// well gives systemd the unit.
class FakeServerSetup implements ServerSetup {
  FakeServerSetup({this.hasUnit = false});

  bool hasUnit;

  /// Each ask whether systemd has the unit, in order.
  final asks = <String?>[];

  /// Each install, in order.
  final installs = <String?>[];

  Completer<void>? held;
  SetupFailed? failure;

  @override
  Future<bool> installed({String? distro}) async {
    asks.add(distro);
    return hasUnit;
  }

  @override
  Future<void> install({String? distro, required Duration within}) async {
    installs.add(distro);
    if (held case final held?) await held.future;
    if (failure case final failure?) throw failure;
    hasUnit = true;
  }
}
