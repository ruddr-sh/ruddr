import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The chats' state (quiet.md, The state; SPEC §20): the agents' CLI sets
/// and drops its blocks, answers your questions on them and reads it back,
/// each call carrying the calling agent's token, from its RUDDR_TOKEN, and
/// acting in that chat; the app follows a chat's state, asks on its blocks
/// and marks what it showed you. Errors are
/// [AgentException]s; a token of no live chat is `unauthorized`.
class StateEndpoint extends Endpoint {
  /// `ruddr state set`: a new version of the caller's block [block] from
  /// [markdown], its first line the block's new line; a first write names
  /// its [title], and [who] replaces the members on it. Returns the CLI's
  /// line, as `s24 · v5`.
  Future<String> setBlock(
    Session session,
    String token,
    String block,
    String? title,
    List<String>? who,
    String markdown,
  ) => RuddrServices.state.set(
    token,
    block,
    title: title,
    who: who,
    markdown: markdown,
  );

  /// `ruddr state drop`: drops the caller's block [block] with its last
  /// [line], under Done today until the next morning. Returns the CLI's
  /// line, as `s24 · dropped`.
  Future<String> drop(
    Session session,
    String token,
    String block,
    String line,
  ) => RuddrServices.state.drop(token, block, line);

  /// `ruddr state show`: the caller's chat's state, printed back.
  Future<String> show(Session session, String token) =>
      RuddrServices.state.show(token);

  /// `ruddr state reply`: answers question [question], as q1, on the
  /// caller's block [block] with [markdown]. Returns the CLI's line, as
  /// `s24 · q2`.
  Future<String> reply(
    Session session,
    String token,
    String block,
    String question,
    String markdown,
  ) => RuddrServices.state.reply(token, block, question, markdown);

  /// Your question [text] on chat [chatId]'s block [block], typed into its
  /// agent; [watch] tells the block with it. Returns the entry. An agent's
  /// process is refused (§20, Only the app speaks for you).
  Future<StateEntry> ask(
    Session session,
    int chatId,
    String block,
    String text,
  ) async {
    await RuddrServices.ownerVoice.check(session);
    return RuddrServices.state.ask(chatId, block, text);
  }

  /// Chat [chatId]'s state: a snapshot of its blocks and of when you last
  /// looked, then each block changed, each one gone and each move of the
  /// mark.
  Stream<StateEvent> watch(Session session, int chatId) =>
      RuddrServices.state.watch(chatId);

  /// Marks chat [chatId]'s state seen up to [at], the time of the newest
  /// version the app showed you, as [watch] gave it; never moved back.
  Future<void> seen(Session session, int chatId, DateTime at) =>
      RuddrServices.state.seen(chatId, at);
}
