import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';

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

/// hc's [error] as the server's own (SPEC §12.1): its kind by hc's, in
/// hc's words; null for an error that isn't hc's. A chat's terminal's
/// (AgentService) and a sign-in's (SignIns).
AgentException? agentErrorOf(Object error) => switch (error) {
  HcException() => AgentException(
    kind: switch (error.kind) {
      'blocked' => AgentErrorKind.blocked,
      'finished' => AgentErrorKind.stopped,
      'not_found' => AgentErrorKind.notFound,
      'invalid_params' || 'spawn_failed' => AgentErrorKind.invalid,
      _ => AgentErrorKind.failed,
    },
    message: error.message,
  ),
  HcUnavailableException() => AgentException(
    kind: AgentErrorKind.unavailable,
    message: error.message,
  ),
  HcProtocolException() => AgentException(
    kind: AgentErrorKind.failed,
    message: error.message,
  ),
  _ => null,
};
