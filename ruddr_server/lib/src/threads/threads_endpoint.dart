import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// A chat's threads (S94; docs/features/threads.md): the app follows a
/// chat's threads, reads their pages, starts them, writes in them, resolves
/// and reads them; the agents' CLI opens, answers and resolves its own
/// chat's, each call carrying the calling agent's token, from its
/// RUDDR_TOKEN. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`.
class ThreadsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// Chat [chatId]'s threads, in the order they were started, then each
  /// change to one, a new one included.
  Stream<ThreadEvent> watch(Session session, int chatId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.threads.watch(chatId),
      );

  /// The page of thread [threadId]'s messages ending at the cursor
  /// [before], or its newest, as `chat.page` reads a chat's: the message it
  /// started from, yours, the turns they started and its agent's messages,
  /// each item marked with it.
  Future<ChatPage> page(Session session, int threadId, String? before) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.threads.page(threadId, before: before),
      );

  /// Starts a thread in chat [chatId] with your [text] and its [images],
  /// sent to its agent tagged with it, the chat's draft kept: from the
  /// chat's message [fromItem], by its item's id, else from nothing;
  /// titled [topic], else by your first words. Returns the thread. An
  /// agent's process is refused (§20, Only the app speaks for you). Its
  /// [chips] reach the agent in its own form (S230), as a message's do.
  /// On the [words] you selected in [fromItem] (S409; docs.md, A note on
  /// words), the thread keeps them and its agent is told them; null for
  /// the whole message, as an app built before S409 calls. With the app's
  /// [sendId] for it, it starts once, through a restart (S629): a start of
  /// an id sent before returns its thread, and the thread carries the id,
  /// on every event of it.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<ChatThread> start(
    Session session,
    int chatId,
    String text, {
    String? topic,
    String? fromItem,
    List<ChatImage>? images,
    List<MessageChip>? chips,
    QuotedWords? words,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.threads.begin(
        chatId,
        text,
        topic: topic,
        fromItem: fromItem,
        words: words,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Your [text] and its [images] in thread [threadId], sent to its agent
  /// tagged with it, the chat's draft kept; a resolved thread opens again.
  /// Returns the thread. An agent's process is refused (§20). Its [chips]
  /// reach the agent in its own form (S230), as a message's do. With the
  /// app's [sendId] for it, it's typed once, through a restart (S301): a
  /// write of an id sent before types nothing, and returns the thread.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<ChatThread> write(
    Session session,
    int threadId,
    String text, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.threads.write(
        threadId,
        text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Resolves thread [threadId]. Returns it. An agent's process is refused
  /// (§20). With the app's [sendId] for it, it's taken once, through a
  /// restart (S629): sent again, it changes nothing, the thread opened
  /// again since or not, and returns the thread.
  Future<ChatThread> resolve(
    Session session,
    int threadId, {
    String? sendId,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.threads.resolve(threadId, sendId: sendId);
  });

  /// Your read of thread [threadId], once the app showed it whole: its
  /// agent's messages up to [upTo], its `agentAt` as the app had drawn it,
  /// are no longer unread, and one that came since is still (S830); with
  /// none, as an app from before says, up to its latest. Returns it.
  /// An agent's process is refused (§20).
  Future<ChatThread> read(Session session, int threadId, {DateTime? upTo}) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.threads.read(threadId, upTo: upTo);
      });

  /// Your [title] for thread [threadId]; blank, its first message's first
  /// words again (L165). Its watchers are told; its number, which its tag
  /// and its agent's calls name it by, stays. Returns it. An agent's
  /// process is refused (§20).
  Future<ChatThread> retitle(
    Session session,
    int threadId,
    String title,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.threads.retitle(threadId, title);
  });

  /// `ruddr thread open`: starts a thread on [topic] in the caller's chat,
  /// its first message [markdown]. Returns the CLI's line, as
  /// `t4 · the release notes`.
  Future<String> open(
    Session session,
    String token,
    String topic,
    String markdown,
  ) => RuddrServices.threads.open(token, topic, markdown);

  /// `ruddr thread reply`: [markdown] in the caller's chat's [thread], as
  /// `t4`, outside the turn your message there started. Returns the CLI's
  /// line, as `t4 · replied`.
  Future<String> reply(
    Session session,
    String token,
    String thread,
    String markdown,
  ) => RuddrServices.threads.reply(token, thread, markdown);

  /// `ruddr thread resolve`: resolves the caller's chat's [thread], as
  /// `t4`. Returns the CLI's line, as `t4 · resolved`.
  Future<String> resolveByAgent(
    Session session,
    String token,
    String thread,
  ) => RuddrServices.threads.resolveByAgent(token, thread);
}
