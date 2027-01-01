import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;
import 'box_drafts.dart' show draftTyped;

/// One chat's history, live stream and draft (SPEC §6, §12.3, §12.4).
/// Errors are [AgentException]s.
class ChatEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// The page of the chat's history ending at [before], or its newest.
  Future<ChatPage> page(Session session, int chatId, {String? before}) =>
      RuddrServices.chats.page(chatId, before: before);

  /// Chat [chatId]'s model whole, as `chats.watchModels` sends a chat's
  /// (S154), read once: for a chat it doesn't list, as an archived one,
  /// or hasn't brought yet (A455), as it opens. Nothing of it follows. With
  /// [cards], the app takes each decision and page as its card reads it,
  /// as `chats.watchModels` has it (S527); an app from before names none,
  /// and takes each whole. With [holdsNone], as an app since S567 asks, a
  /// review no chat holds is among its pages, its [Page.chatId] 0; an app
  /// before it is sent none. With [messagesFirst], as an app since S728 asks
  /// of a chat its stream lists and hasn't brought yet, it answers once the
  /// chat's messages are read: its [ChatModel.follows] names every other
  /// part, which the stream's own copy brings, and its [ChatModel.answerKey]
  /// when that copy has caught up with it. Read whole all the same for a
  /// chat no stream of the app that calls holds; a server from before
  /// ignores it, and reads it whole. With [recentUnits], its state's units
  /// are as `chats.watchModels` has them (S924). `notFound` for a chat the
  /// server doesn't have.
  Future<ChatModel> model(
    Session session,
    int chatId, {
    bool? cards,
    bool? holdsNone,
    bool? messagesFirst,
    bool? recentUnits,
  }) => RuddrServices.chatModels.model(
    chatId,
    cards: cards ?? false,
    holdsNone: holdsNone ?? false,
    recentUnits: recentUnits ?? false,
    messagesFirstTo: messagesFirst ?? false ? Pairing.appOf(session) : null,
  );

  /// The page of chat [chatId]'s history ending at the cursor [before],
  /// above its current turn (S154): its items cut as its model's are, with
  /// the decisions and pages its cards and lines hold, each as it stands.
  /// The first takes its turn's `before`, each next one the page's. Sent
  /// as soon as its items are read while a `chats.watchModels` stream of
  /// the app that calls holds the chat (chat-open/p1 A): its records come
  /// on that stream, then a `follows` keyed by [before]
  /// (ChatHistory.follows). With [pieces], a page is as long as what the
  /// thread draws of it fills the devices' view, a piece more, each
  /// message, line alone and run whole, a run as its last four lines and
  /// a rest, where the chat's map is cut (S598); without it, and past
  /// there, a page holds the transcripts' items as far as a page reads,
  /// as an older app reads them. With [holdsNone], as [model]'s.
  Future<ChatHistory> history(
    Session session,
    int chatId,
    String before, {
    bool? pieces,
    bool? holdsNone,
  }) => RuddrServices.chatModels.historyBefore(
    chatId,
    before,
    app: Pairing.appOf(session),
    pieces: pieces ?? false,
    holdsNone: holdsNone ?? false,
  );

  /// The history above chat [chatId]'s turn that fills the first view of
  /// the devices' chat panel (A170), as its model would hold it, for the
  /// fill [key] names (ChatTurn.fillKey): a member's, whose model leaves
  /// it out, read as it opens. Its items cut as a model's are, each run
  /// held as it shows open, with the decisions and pages its cards and
  /// lines hold; its `before` the cursor a scroll up reads on from; its
  /// `fillKey` the key it filled for, the server's now, which a key that
  /// isn't it gets at once with no items. Its records come as [history]'s
  /// do, its `follows` keyed by [key] (chat-open/p1 A). With [holdsNone],
  /// as [model]'s. `notFound` for a chat the server doesn't have.
  Future<ChatHistory> fill(
    Session session,
    int chatId,
    String key, {
    bool? holdsNone,
  }) => RuddrServices.chatModels.fill(
    chatId,
    key,
    app: Pairing.appOf(session),
    holdsNone: holdsNone ?? false,
  );

  /// The item of chat [chatId] whole that [wholeAt] names (S154): one its
  /// model or its history sent cut, read from its transcript's line as
  /// it's opened; take its texts, which its line alone tells whole.
  /// `invalid` for a place the server didn't write, `notFound` for a line
  /// that no longer holds it.
  Future<ChatItem> item(Session session, int chatId, String wholeAt) =>
      RuddrServices.chatModels.item(chatId, wholeAt);

  /// Chat [chatId]'s message [itemId] whole, by its item's id, however far
  /// back it was said (A626): what a thread you're about to start is on,
  /// for a device whose pages don't hold it. `notFound` for no such message.
  Future<ChatItem> message(Session session, int chatId, String itemId) =>
      RuddrServices.chatModels.message(chatId, itemId);

  /// The chat's map (S119; scroll.md, Build notes): its history in
  /// stretches of about a page, the oldest first, each with when it ran,
  /// what the thread draws of it (bubbles, folded runs, lines alone) and
  /// the cursor [page] reads the page that holds it with; and where each
  /// of its days starts, by the server's local clock. Its stream's `map`
  /// events bring what changes as it grows. Opening the thread at a
  /// stretch or a day is [page] with that stretch's cursor.
  Future<ChatMap> map(Session session, int chatId) =>
      RuddrServices.chats.map(chatId);

  /// What the chat's Pages lists after its open pages (S103; live.md, The
  /// chat's Pages; in place of SPEC §12.3's artifacts.list): its artifacts,
  /// then every link that went by in it, each once, the newest first, read
  /// from its agent's record, local ones marked; none you removed, until
  /// it goes by again.
  Future<ChatLinks> links(Session session, int chatId) =>
      RuddrServices.chats.links(chatId);

  /// The chat's artifact at [url] pictured in the app's [dark] or light
  /// theme (S113): the file it was last published from, its top at 1,280
  /// by 800 as WebP, as a page's version is pictured; kept per artifact and
  /// version, taken the first time it's asked for, so it may take some
  /// seconds. Null when the chat lists no such artifact, its file has gone,
  /// or it can't be pictured.
  Future<ByteData?> artifactPicture(
    Session session,
    int chatId,
    String url,
    bool dark,
  ) => RuddrServices.chats.artifactPicture(chatId, url, dark: dark);

  /// Removes the link to [url] from the chat's Pages (S103), on every
  /// device, until it goes by in the chat again. An agent's process is
  /// refused (§20, Only the app speaks for you).
  Future<void> removeLink(Session session, int chatId, String url) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.agents.removeLink(chatId, url);
      });

  /// What chat [chatId] is on, on GitHub (S1027; review.md, *What a chat is
  /// on*): first as it stands, empty for nothing, then whole each time any of it
  /// moves. For the chat in front alone: while an app listens, its pull requests
  /// are read as those of its cards are, in the same question. `notFound` for a
  /// chat the server doesn't have.
  Stream<ChatOn> watchOn(Session session, int chatId) =>
      RuddrServices.reviews.chatOn(chatId);

  /// × on pull request or issue [number] of [repository], as `owner/name`, that
  /// you linked in chat [chatId] (S1027): the chat is on it no more, on every
  /// device, until its address comes in a later message of yours. One it's on
  /// some other way stays, and one it isn't on is no error. An agent's process
  /// is refused (§20, Only the app speaks for you).
  Future<void> unlink(
    Session session,
    int chatId,
    String repository,
    int number,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.unlink(chatId, repository, number);
  });

  /// `resync` first, then live items, status and turns.
  Stream<ChatEvent> watch(Session session, int chatId) async* {
    yield* RuddrServices.chats.watch(chatId);
  }

  /// Where each of chat [chatId]'s subagents is (S976), while its app shows
  /// them: first as they stand, those at work and the newest that ended, then
  /// whole each time that moves, a step or a count of tokens at most once a
  /// second. Only while an app listens is any of it read. `notFound` for a chat
  /// the server doesn't have.
  Stream<SubagentsNow> watchSubagents(Session session, int chatId) =>
      RuddrServices.background.watchSubagents(chatId);

  /// The run of chat [chatId]'s subagent [id], by its [BackgroundRun.id] or
  /// its call's [CallRun.id] (S976): what it says of itself, then its newest
  /// page, then what comes in it. One that ended opens too, for as long as its
  /// agent's program keeps what it wrote; what can be read of it is its
  /// [SubagentRun.record]. `notFound` for a chat the server doesn't have.
  Stream<SubagentEvent> watchSubagent(
    Session session,
    int chatId,
    String id,
  ) => RuddrServices.background.watchSubagent(chatId, id);

  /// The page of that run ending at [before], or its newest, as [page] gives a
  /// chat's (S976); an item cut in it reads whole by [item], as a chat's does.
  /// `notFound` for a subagent whose transcript is gone, too; `invalid` for a
  /// cursor this server did not make.
  Future<ChatPage> subagentPage(
    Session session,
    int chatId,
    String id, {
    String? before,
  }) => RuddrServices.background.page(chatId, id, before: before);

  /// What was said in that run that holds every one of [words], as [find] tells
  /// a chat's (S976): what it was asked, where its agent wrote it plain, its
  /// words and its notes, each by its item's id and time. It takes the place of
  /// the app's search before, a chat's too, and that one its own.
  Stream<ChatFound> findSubagent(
    Session session,
    int chatId,
    String id,
    String words,
  ) => RuddrServices.finds.find(
    chatId,
    words,
    app: Pairing.appOf(session),
    subagent: id,
  );

  /// What the command [id] that chat [chatId]'s agent left running, or one of
  /// its subagents, by its [BackgroundRun.id], printed so far (S976): first as
  /// it stands, then whole each time it moves, at most once a second, until it
  /// ended. `notFound` for a chat the server doesn't have, or a command it
  /// doesn't know.
  Stream<CommandPrinted> watchCommand(
    Session session,
    int chatId,
    String id,
  ) => RuddrServices.background.watchCommand(chatId, id);

  /// What was said in chat [chatId] that holds every one of [words], as you
  /// typed them (S758; `find_words.dart` of the client's reads them), the
  /// newest first, as its transcripts are read back: your messages, its
  /// agent's, the mails between it and other agents, the images you
  /// attached by their names, and its decisions, pages and threads by
  /// theirs, or by their code typed alone, as `p4` or `t3`. What was said in
  /// a side thread is found as the thread, once, by its newest message that
  /// holds them (S836), as no page of the chat's holds that message. An
  /// item found opens at its time, by its id. It ends with its
  /// last word ([ChatFound.done]); as you stop listening; or, with none, as
  /// the app that calls looks for something else. Nothing of it is kept.
  /// `notFound` for a chat the server doesn't have.
  Stream<ChatFound> find(Session session, int chatId, String words) =>
      RuddrServices.finds.find(chatId, words, app: Pairing.appOf(session));

  /// Replaces chat [chatId]'s draft with [text], and its [images] in their
  /// places, its [chips] and what the app keeps beside them, [extra], as
  /// `drafts.set` takes them (S748); with no words and no picture, it's
  /// cleared: the last write wins, from any device. An app from before gives
  /// none of the three, and what the draft held of them stays. Words a device
  /// held say how long ago you typed them, [typedAgo], and over which draft,
  /// [typedOver], and any say which of the device's writes it is, [write], as
  /// `drafts.set` takes them. Answers with
  /// the draft stored and its number, which the chat's watchers get as a
  /// `draft` event, or with the one that stands, typed or cleared after them;
  /// `notFound` for a picture the server keeps no more.
  Future<ChatDraft> setDraft(
    Session session,
    int chatId,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    DraftWrite? write,
  }) => RuddrServices.agents.setDraft(
    chatId,
    text,
    images: images,
    chips: chips,
    extra: extra,
    typed: draftTyped(typedAgo, typedOver, write),
  );

  /// Stages [text], the words of chat [chatId]'s box, with its [images],
  /// [chips] and [extra] as [setDraft] takes them, on top of its staged
  /// messages, and clears its draft as a send does (S118; chat.md, Stage a
  /// message, send another, bring it back): one change, numbered as a
  /// draft's write is, whose number is the staged message's id. Answers
  /// with the draft stored, its staged messages with it, which the chat's
  /// watchers get as a `draft` event. `invalid` for no words and no picture.
  ///
  /// With [sendId], the app's id for it, it's staged once (S714): a call of
  /// an id staged before stages nothing, once it was brought back or
  /// discarded too, and answers with the draft the first stored, its number
  /// that message's id, whatever changed since; an app built before S714
  /// calls without.
  Future<ChatDraft> stage(
    Session session,
    int chatId,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    String? sendId,
  }) => RuddrServices.agents.stage(
    chatId,
    text,
    images: images,
    chips: chips,
    extra: extra,
    sendId: sendId,
  );

  /// Brings chat [chatId]'s staged message [stagedId] back as its draft
  /// (S118), the draft's words, when it holds any, staged in its place in
  /// the same change. Answers as [stage] does; `notFound` for a message the
  /// chat no longer stages, brought back or discarded on any device.
  Future<ChatDraft> bringBack(Session session, int chatId, int stagedId) =>
      RuddrServices.agents.bringBack(chatId, stagedId);

  /// Discards chat [chatId]'s staged message [stagedId] (S118), the draft
  /// left as it is. Answers as [stage] does; `notFound` as [bringBack].
  Future<ChatDraft> discardStaged(
    Session session,
    int chatId,
    int stagedId,
  ) => RuddrServices.agents.discardStaged(chatId, stagedId);

  /// The bytes of chat [chatId]'s image [imageId], one a message of yours
  /// carried (S72), as its item's `images` names it: from the chat's own
  /// folder, never any other path; `notFound` for one that isn't there.
  Future<ByteData> image(Session session, int chatId, String imageId) =>
      RuddrServices.agents.image(chatId, imageId);
}
