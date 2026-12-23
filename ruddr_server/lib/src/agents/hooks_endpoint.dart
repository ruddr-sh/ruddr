import 'package:hc_client/hc_client.dart' show HcTerminal;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import 'agent_views.dart';

/// What Ruddr's hooks send the server as it came, for it to read and stamp
/// (S268; platform.md, What every machine needs: hooks need neither GNU's
/// `date` nor `jq`, the server stamps the time), through the agents' CLI,
/// each call carrying the calling agent's token, from its RUDDR_TOKEN.
class HooksEndpoint extends Endpoint {
  /// `ruddr hook statusline`: the line Claude's status line drew in hc
  /// terminal [terminal], from its HC_TERMINAL_ID, its input [input] as
  /// JSON, which the server labels the terminal from (StatusLines): a
  /// chat's, by its agent's token, or that of a subscription's read with no
  /// message under way, by the read's own (S664; TokenReads.takes).
  ///
  /// Throws [AgentException] `unauthorized` for any other token, one of a
  /// read that ended among them, or for a terminal that isn't its chat's or
  /// its read's.
  Future<void> statusLine(
    Session session,
    String token,
    String terminal,
    String input,
  ) async {
    final agents = RuddrServices.agents;
    await agents.untilRead();
    final hc = agents.gateway.terminals[terminal];
    if (hc == null || !_owns(token, hc)) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'this line carries no token of the chat its terminal runs: only '
            'an agent the app started labels its own',
      );
    }
    await RuddrServices.statusLines.take(
      terminal,
      input,
      started: hc.createdMs,
    );
  }

  /// Whether [token] is that of the chat, or of the read of a subscription,
  /// that [terminal] runs.
  static bool _owns(String token, HcTerminal terminal) => switch (RuddrServices
      .agents
      .chatOfToken(token)) {
    final chat? => chatIdOf(terminal) == chat.id,
    null => RuddrServices.machine.tokenReads?.takes(token, terminal) ?? false,
  };
}
