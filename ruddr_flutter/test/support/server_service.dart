import 'package:ruddr_flutter/src/shell/server_service.dart';

// This computer's service manager as the start states' tests answer it
// (A539), in place of launchd or systemd.

/// A service manager by which the server [stands], and which keeps each time
/// it's asked, by the distro, none for WSL's default or outside WSL, and
/// each time its switch's place is opened.
class FakeServerService implements ServerService {
  FakeServerService(this.stands);

  ServerStands stands;

  /// Each ask to start a server that ended, in order.
  final asks = <String?>[];

  /// How many times the switch's place was opened.
  var opened = 0;

  /// Why the server couldn't start, as it says from each start on; none for
  /// one that hasn't said.
  String? why;

  @override
  Future<String?> whyNotStarted() async => why;

  @override
  Future<ServerStands> startEnded({String? distro}) async {
    asks.add(distro);
    return stands;
  }

  @override
  Future<void> openSwitch() async => opened++;
}
