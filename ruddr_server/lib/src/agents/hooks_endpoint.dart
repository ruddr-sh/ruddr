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
  /// JSON, which the server labels the terminal from (StatusLines).
  ///
  /// Throws [AgentException] `unauthorized` for a token of no live chat,
  /// or a terminal that isn't its chat's.
  Future<void> statusLine(
    Session session,
    String token,
    String terminal,
    String input,
  ) async {
    final agents = RuddrServices.agents;
    await agents.untilRead();
    final chat = token.isEmpty ? null : agents.chatOfToken(token);
    final hc = agents.gateway.terminals[terminal];
    if (chat == null || hc == null || chatIdOf(hc) != chat.id) {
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
}
