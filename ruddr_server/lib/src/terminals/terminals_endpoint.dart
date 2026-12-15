import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// A chat's own terminals (S378; terminal.md, *A chat's own terminals*):
/// login shells of yours in hc, each its team's, listed with what hc
/// reports of them. Errors are [AgentException]s.
class TerminalsEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Chat [chatId]'s terminals, its team's: a member's chat lists its
  /// coordinator's. All of them first, then all of them again each time
  /// that changes.
  Stream<TerminalsEvent> watch(Session session, int chatId) =>
      RuddrServices.terminals.watch(chatId);

  /// Project [projectId]'s terminals, every chat's of it, by chat, as
  /// [watch] gives a chat's: a chat with none has none listed.
  Stream<TerminalsEvent> watchProject(Session session, int projectId) =>
      RuddrServices.terminals.watchProject(projectId);

  /// Starts a terminal of yours from chat [chatId]: your login shell, its
  /// team's, in the team's chat's folder. Returns it as hc started it.
  /// Yours alone: an agent's process is refused (§20, Only the app speaks
  /// for you).
  Future<ChatTerminal> open(Session session, int chatId) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.terminals.open(chatId),
      );

  /// The terminal of yours at [address], as `agents.sizedTerminal` streams
  /// an agent's: sized to the narrowest view open on it, typed into with
  /// the bytes [view] types, through that one sizer, and never narrow, as
  /// no reader watches it. One whose shell ended gives its last screen,
  /// then its end. Opening and closing it marks it seen, for every device.
  /// Only the app watches and types: an agent's process is refused.
  Stream<TerminalEvent> view(
    Session session,
    String address,
    Stream<TerminalView> view,
  ) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.terminals.view(address, view);
  }

  /// A tab's ×: stops the terminal of yours at [address] and removes it,
  /// or removes it once its shell ended. Yours alone: an agent's process
  /// is refused.
  Future<void> end(Session session, String address) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.terminals.end(address),
      );
}
