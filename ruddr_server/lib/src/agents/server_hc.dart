import 'package:hc_client/hc_client.dart';

/// What the server's gateway to hc follows and needs (SPEC §7.1, §7.4).
/// The package's defaults are every terminal, from any core with framed
/// mode and the event channel.
abstract final class ServerHc {
  /// The terminals the server launched, labelled `app=ruddr`: the mirror
  /// holds them alone.
  static const filter = {'app': 'ruddr'};

  /// The features the server needs of a core: the package's, and `status`,
  /// its agents' own reports.
  static const requiredFeatures = {
    ...HcConnection.defaultRequiredFeatures,
    'status',
  };
}

/// How the server ends a terminal of its own (S104): Stop's, a chat's
/// record's end, a second agent's, and a subscription's read with no
/// message (S223; TokenReads).
extension TerminalEnd on HcGateway {
  /// Ends the program at [address], hc's `terminal.kill`, then removes its
  /// terminal once the program ended or [within] passed, by [now]. Throws
  /// what hc throws, [HcException] `not_found` for a terminal it no longer
  /// holds.
  Future<void> endTerminal(
    String address, {
    required Duration within,
    DateTime Function() now = DateTime.now,
  }) async {
    var terminal = await kill(address);
    final deadline = now().add(within);
    while (terminal.live && now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      terminal = await get(address);
    }
    await rm(address);
  }
}
