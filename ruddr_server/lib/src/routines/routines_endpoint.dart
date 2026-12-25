import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The routines agents set (S682; routines.md): the app follows a
/// project's, and those that go with a chat, switches one off and on, and
/// deletes it, with its Undo; the agents' CLI, `ruddr routine`, sets,
/// lists, switches and drops its own chat's, each call carrying the calling
/// agent's token, from its RUDDR_TOKEN, and returning the CLI's lines.
/// Nothing in the app sets one. Errors are [AgentException]s; a token of no
/// live chat is `unauthorized`.
class RoutinesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// Project [projectId]'s routines, those of the chats in no project for
  /// none: all of them first, then each that changed ([Routines.watch]).
  Stream<RoutinesEvent> watch(Session session, int? projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.routines.watch(projectId),
      );

  /// The routines that go with chat [chatId] as it's deleted, its members'
  /// and an archived one's too: all of them first, then each that changed
  /// ([Routines.watchWith]; S745).
  Stream<RoutinesEvent> watchWith(Session session, int chatId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.routines.watchWith(chatId),
      );

  /// Its switch: turns routine [id] on, from its next time on, or off
  /// ([Routines.setActive]). Yours alone.
  Future<void> setActive(Session session, int id, bool active) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.routines.setActive(id, active),
      );

  /// Deletes routine [id] ([Routines.delete]). Yours alone.
  Future<void> delete(Session session, int id) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.routines.delete(id),
      );

  /// Undo of its Delete: routine [id] as it was ([Routines.undelete]).
  /// Yours alone.
  Future<void> undelete(Session session, int id) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.routines.undelete(id),
      );

  /// `ruddr routine set <name> --cron "<cron>"` ([Routines.set]), each run
  /// starting its chat fresh first with [startsFresh], its `--fresh`
  /// (S705); null, as a CLI before it sends none, for one that goes on.
  Future<String> set(
    Session session,
    String token,
    String name,
    String cron,
    String instructions, {
    bool? startsFresh,
  }) => RuddrServices.routines.set(
    token,
    name,
    cron,
    instructions,
    startsFresh: startsFresh ?? false,
  );

  /// `ruddr routine ls` ([Routines.list]).
  Future<String> list(Session session, String token) =>
      RuddrServices.routines.list(token);

  /// `ruddr routine on <name>` and `off <name>` ([Routines.turn]).
  Future<String> turn(Session session, String token, String name, bool on) =>
      RuddrServices.routines.turn(token, name, on: on);

  /// `ruddr routine drop <name>` ([Routines.drop]).
  Future<String> drop(Session session, String token, String name) =>
      RuddrServices.routines.drop(token, name);
}
