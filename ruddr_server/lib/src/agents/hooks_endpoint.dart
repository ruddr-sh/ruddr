import 'dart:async';

import 'package:hc_client/hc_client.dart' show HcTerminal;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../transcripts/adapter.dart' show jsonObject;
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

  /// `ruddr hook stop`: the turn the calling agent ends, its Stop hook's
  /// input [input] as JSON (S749; loading.md, *A disk that takes no
  /// writes*), whose `last_assistant_message`, its last words, the server
  /// shows from memory where the agent's own record can't take them
  /// (LastWords). It returns at once: that record has a moment to.
  ///
  /// Throws [AgentException] `unauthorized` for a token of no chat's agent.
  Future<void> stop(Session session, String token, String input) async {
    final agents = RuddrServices.agents;
    await agents.untilRead();
    final chat = agents.chatOfToken(token);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            'this turn carries no token of a chat: only an agent the app '
            'started tells its own',
      );
    }
    if (jsonObject(input)?['last_assistant_message'] case final String words) {
      unawaited(RuddrServices.lastWords.take(chat.id!, words));
    }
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
