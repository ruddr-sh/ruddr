import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The agents of the chats (SPEC §12.3). Errors are [AgentException]s.
class AgentsEndpoint extends Endpoint {
  /// The fleet: a snapshot, then changes, and a fresh snapshot after each
  /// hc resync.
  Stream<FleetEvent> watchFleet(Session session) =>
      CommandServices.agents.watchFleet();

  /// Starts a chat's agent with the §8 recipe, and creates its chat row;
  /// with a session, resumes it in the new chat (§8.5).
  Future<AgentView> launch(Session session, LaunchRequest request) =>
      CommandServices.agents.launch(request);

  /// Brings [request]'s session in (§8.5), again as often as it's asked:
  /// into a new chat, or the chat that holds it, its agent there already
  /// or its stuck launch gone again. Says which it did.
  Future<BringInResult> bringIn(Session session, LaunchRequest request) =>
      CommandServices.agents.bringIn(request);

  /// The sessions of [kind] in [folder] that no chat holds, newest first,
  /// at most 20, for `bring_in.dart --list` (§8.5).
  Future<List<AgentSession>> sessions(
    Session session,
    AgentKind kind,
    String folder,
  ) => CommandServices.agents.sessions(kind, folder);

  /// Sends [text] straight in (D11); with [interrupt], stops the turn first.
  Future<void> send(
    Session session,
    String agentId,
    String text, {
    bool? interrupt,
  }) => CommandServices.agents.send(
    agentId,
    text,
    interrupt: interrupt ?? false,
  );

  /// Presses the agent's stop key.
  Future<void> interrupt(Session session, String agentId) =>
      CommandServices.agents.interrupt(agentId);

  /// The agent's screen as text and when it was read, for the screen view;
  /// the app asks every second while it's open.
  Future<ScreenView> screen(Session session, String agentId) =>
      CommandServices.agents.screen(agentId);

  /// Presses one key in the agent's terminal: a character, or `enter`,
  /// `esc`, `tab`, `shift+tab`, `backspace`, `up`, `down`, `left`, `right` or
  /// `ctrl+c`. The chat shows it as a line.
  Future<void> keys(Session session, String agentId, String key) =>
      CommandServices.agents.keys(agentId, key);

  /// Ends the agent's program and removes its terminal.
  Future<void> stop(Session session, String agentId) =>
      CommandServices.agents.stop(agentId);
}
