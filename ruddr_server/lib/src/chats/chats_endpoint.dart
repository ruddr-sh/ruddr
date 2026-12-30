import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart' show Pairing;
import '../services.dart';

/// The rail's rows (SPEC §12.3), the chats' names (§19), when you saw
/// them (S82), and their compaction (§22). Errors are [AgentException]s.
class ChatsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// Every chat, the most recently active first, then each change. With
  /// [agents], as an app since A621 asks, each agent's descriptor comes
  /// ahead of them, at once, as `agents.descriptors` reads it, so that the
  /// app asks for none; an app from before names nothing, and asks.
  Stream<ChatListEvent> watchList(Session session, {bool? agents}) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.chatList.watchList(tellsAgents: agents ?? false),
      );

  /// Every chat not archived as it stands, one stream per device (S154):
  /// `listed` first, then each chat's model, its current turn, its draft
  /// and the parts read with it, sent as soon as its turn's items are
  /// read, each other part (the decisions and pages it holds, its map,
  /// state, threads, screen and history's date) after it as it's read,
  /// with a `follows` as those on their way shrink (chat-open/p1 A); then
  /// only what changes, in order. Each opening, one after a drop included,
  /// begins again so, for the app to replace what it held. [view], the
  /// device's largest view of a chat, is what each chat's history above
  /// its turn fills (A170), with the other devices'. The records of the
  /// pages of history the app reads (`chat.history`, `chat.fill`) come on
  /// its streams. With [cards], the app takes each decision and page as its
  /// card reads it, then what moved of it (S527; chat-open/p2 A); an app
  /// from before names none, and takes each whole, as it moves too. With
  /// [holdsNone], as an app since S567 asks, a review no chat holds is on
  /// it, its [Page.chatId] 0; an app before it is sent none. With
  /// [holds], the app takes marks (S643): it names each chat it holds by
  /// the mark that came with it, none as it first opens, and the server
  /// sends of those only what isn't as the app holds it; an app from
  /// before names nothing, and gets no mark. With [recentUnits], as an app
  /// since S924 asks, a coordinator's state holds its team's units open or
  /// over in the last day alone, `state.earlierUnits` reading the week's
  /// others; an app from before names none, and gets them all. [shows] is the
  /// chat the app opens on, read before the others as the server starts (S840);
  /// an app from before names none.
  Stream<ChatModelEvent> watchModels(
    Session session,
    ChatView? view, {
    bool? cards,
    bool? holdsNone,
    List<HeldChat>? holds,
    bool? recentUnits,
    int? shows,
  }) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.chatModels.watch(
      view: view,
      app: Pairing.appOf(session),
      cards: cards ?? false,
      holdsNone: holdsNone ?? false,
      holds: holds,
      recentUnits: recentUnits ?? false,
      shows: shows,
    ),
  );

  /// Every chat where [words] were said (S836), as a Find in one finds them
  /// (`chat.find`), an archived one too: each once, with the newest line that
  /// says them and how many do, the latest chats first, as they're found. It
  /// ends with its last word ([ChatsFound.done]); as you stop listening; or,
  /// with none, as the app that calls looks for something else: a key typed on
  /// ends the look before it. Nothing of it is kept. Yours alone, as a Find in
  /// one chat is: an agent's token is refused.
  Stream<ChatsFound> findSaid(Session session, String words) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.finds.findSaid(words, app: Pairing.appOf(session)),
      );

  /// Names chat [chatId] [name], yours: its row shows it over its agent's
  /// titles, on every device. Null or blank clears it, and the latest title
  /// shows again. The last call wins. Answers with nothing once it's named
  /// (L476).
  Future<void> rename(Session session, int chatId, String? name) =>
      RuddrServices.ownerVoice.checked(session, () async {
        await RuddrServices.agents.rename(chatId, name);
      });

  /// Gives chat [chatId] [role] after it's made (S133), null or blank for
  /// no role: a running agent takes it as it relaunches at its next idle
  /// moment, on its own session, model and effort, a paused one as it
  /// resumes; its row's role names it once it's in. Its own role again
  /// calls off one waiting. Answers once the role waits on its row. An
  /// agent's process is refused (§20, Only the app speaks for you): a
  /// role's instructions are words its agent follows.
  Future<void> setRole(Session session, int chatId, String? role) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.agents.setRole(chatId, role);
      });

  /// Delete (S101; agents.md, A chat's menu, Delete): Ruddr forgets chat
  /// [chatId], any chat, archived or not, and a coordinator's members with
  /// it: its messages, its name and its face; its row goes from the list,
  /// told as `removed`. Its pages and decisions stay with the project, and
  /// its agent ends, its session never deleted: Claude's or Codex's still,
  /// which Bring in can find again. Answers once it's forgotten. An agent's
  /// process is refused (§20, Only the app speaks for you).
  Future<void> delete(Session session, int chatId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.deletes.delete(chatId);
      });

  /// Marks chat [chatId] seen by you now (S82), as the app shows it and as
  /// it stops showing it: its row's seenAt takes the server's clock, kept
  /// across restarts, on every device. With [shows], whether it shows from
  /// now on on the device that calls (S520): one that shows has its reads
  /// go first among the start's, and its model first on that device's
  /// stream, told again as the app's connection comes back. With [upTo],
  /// the latest `forYouAt` the app had drawn of the chat and its members, the
  /// start of time for none, an event for you that came since is news still,
  /// on every device (S830): seenAt stops there, never moved back. An app
  /// from before names neither. An agent's process is refused (§20, Only the
  /// app speaks for you).
  Future<void> seen(
    Session session,
    int chatId, {
    bool? shows,
    DateTime? upTo,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.chatList.seen(
      chatId,
      shows: shows,
      device: Pairing.appOf(session),
      upTo: upTo,
    );
  });

  /// Compacts chat [chatId]'s agent: `/compact` goes in once its turn has
  /// ended and nothing waits, at once when that is so already. Its line
  /// shows you as the cause.
  Future<void> compact(Session session, int chatId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.compactor.compact(chatId),
      );

  /// Turns the idle rule on or off for chat [chatId]: whether the server
  /// compacts its agent after 50 idle minutes with a context over 150k
  /// tokens. The last call wins.
  Future<void> setAutoCompact(Session session, int chatId, bool on) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.agents.setAutoCompact(chatId, on),
      );

  /// `ruddr chat rename [<chat>]`, your housekeeping on your ask (S358;
  /// SPEC §20): names the chat [chat] reaches for the caller, its own for
  /// none, [name], as [rename] does. Returns the CLI's line, as
  /// `chat 12 · renamed`.
  Future<String> renameByAgent(
    Session session,
    String token,
    String? chat,
    String name,
  ) => RuddrServices.housekeeping.renameChat(token, chat, name);

  /// `ruddr chat archive [<chat>]` (S358): archives the chat [chat]
  /// reaches, as `agents.archive` does. Returns the CLI's line, as
  /// `chat 12 · archived`.
  Future<String> archiveByAgent(Session session, String token, String? chat) =>
      RuddrServices.housekeeping.archiveChat(token, chat);

  /// `ruddr chat delete <chat>` (S358): deletes the chat [chat] reaches,
  /// as [delete] does, never the caller's own or its coordinator's.
  /// Returns the CLI's line, as `chat 12 · deleted`.
  Future<String> deleteByAgent(Session session, String token, String? chat) =>
      RuddrServices.housekeeping.deleteChat(token, chat);

  /// `ruddr chat ls` (S358): the chats the list holds, archived ones too,
  /// a line each. Returns the CLI's lines.
  Future<String> listByAgent(Session session, String token) =>
      RuddrServices.housekeeping.chats(token);
}
