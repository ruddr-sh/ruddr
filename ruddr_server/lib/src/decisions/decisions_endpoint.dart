import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The decisions (SPEC §25; decisions.md): the agents' CLI opens, patches,
/// captures, settles and links them, reads them back and replies to your
/// notes and answers, which reach it typed in (S157), each call carrying
/// the calling agent's token, from its RUDDR_TOKEN, and acting in that
/// chat's project;
/// the app follows them, reads their versions, captures and threads, and
/// writes your notes and answers. Errors are [AgentException]s; a token of
/// no live chat is `unauthorized`.
class DecisionsEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// `ruddr decision open`: opens a decision of [kind] in [topic], from its
  /// [markdown], waited for with [waits], else going on with [goesOnWith];
  /// a page's question, pinned to the topic's page with [pageAt] (`--at`),
  /// [pageOn] (`--on`) and [fromNote] (`--from`), which a CLI built before
  /// pages doesn't send; a check's [checkAnswer] (`--answer`, S86), the
  /// word its one answer says, Done when none, as from a CLI built before
  /// it. Returns the CLI's line, as `shell/p8 · waiting · v1`.
  Future<String> open(
    Session session,
    String token,
    String topic,
    DecisionKind kind,
    bool waits,
    String? goesOnWith,
    String markdown, {
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? checkAnswer,
  }) => RuddrServices.decisions.open(
    token,
    topic: topic,
    kind: kind,
    waits: waits,
    goesOnWith: goesOnWith,
    markdown: markdown,
    pageAt: pageAt,
    pageOn: pageOn,
    fromNote: fromNote,
    checkAnswer: checkAnswer,
  );

  /// `ruddr hook ask`, from Claude's AskUserQuestion hook (S66): opens a
  /// decision for each question of [input], the hook's input as it came,
  /// as JSON (S268), each waiting for your answer, and returns what the
  /// hook tells the agent as it denies the call, naming them.
  Future<String> ask(Session session, String token, String input) =>
      RuddrServices.decisions.ask(token, input);

  /// `ruddr decision show`: the caller's decision [id], as `shell/p8`, at
  /// [version], else its latest: a line with its state and, while it's
  /// open, whom it waits on, then the version's Markdown.
  Future<String> show(
    Session session,
    String token,
    String id,
    int? version,
  ) => RuddrServices.decisions.show(token, id, version: version);

  /// `ruddr decision patch`: replaces the caller's decision [id]'s block
  /// [block] with [markdown], or appends it as the next option, in a new
  /// version. Returns the CLI's line, as `shell/p8 · v2 · block A`.
  Future<String> patch(
    Session session,
    String token,
    String id,
    String block,
    String markdown,
  ) => RuddrServices.decisions.patch(token, id, block, markdown);

  /// `ruddr decision capture`: copies the PNGs at [paths], absolute, into
  /// the caller's decision [id]'s captures, each replacing one of its name.
  /// Returns the CLI's line, as `8 captures replaced on a`.
  Future<String> addCaptures(
    Session session,
    String token,
    String id,
    List<String> paths,
  ) => RuddrServices.decisions.addCaptures(token, id, paths);

  /// `ruddr decision wait`: puts the caller's decision [id], not blocking,
  /// in Needs you. Returns the CLI's line.
  Future<String> wait(Session session, String token, String id) =>
      RuddrServices.decisions.wait(token, id);

  /// `ruddr decision settle`: settles the caller's decision [id] on
  /// [options], keeping their captures and deleting the rest. Returns the
  /// CLI's line, as `shell/p8 · settled on A · 8 captures kept, 8 deleted`.
  Future<String> settle(
    Session session,
    String token,
    String id,
    List<String> options,
  ) => RuddrServices.decisions.settle(token, id, options);

  /// `ruddr decision withdraw`: takes back the caller's chat's decision
  /// [id], opened by mistake, with [reason] (S83): it waits on no one and
  /// reads Withdrawn. Returns the CLI's line, as `shell/p8 · withdrawn`.
  Future<String> withdraw(
    Session session,
    String token,
    String id,
    String reason,
  ) => RuddrServices.decisions.withdraw(token, id, reason);

  /// `ruddr decision link`: links [commits] to the caller's decision [id],
  /// each of the project's repository, that of [folder], where the command
  /// ran, or another its project's chats work in (S702); a CLI built
  /// before it doesn't send [folder]. Returns the CLI's line, as
  /// `search/p2 · built · 3 commits`.
  Future<String> link(
    Session session,
    String token,
    String id,
    List<String> commits, {
    String? folder,
  }) => RuddrServices.decisions.link(token, id, commits, folder: folder);

  /// `ruddr decision list --open`: the caller's project's open decisions,
  /// one line each.
  Future<String> listOpen(Session session, String token) =>
      RuddrServices.decisions.listOpen(token);

  /// `ruddr decision find`: the ids of the caller's project's decisions
  /// that [text] finds, as [search] finds them.
  Future<String> find(Session session, String token, String text) =>
      RuddrServices.decisions.find(token, text);

  /// `ruddr decision reply`: replies to your note or answer [note] in the
  /// caller's decision [id] with [markdown]. Returns the reply's id, as
  /// `n2`.
  Future<String> reply(
    Session session,
    String token,
    String id,
    String note,
    String markdown,
  ) => RuddrServices.decisions.reply(token, id, note, markdown);

  /// Every decision's pointer row, with what a row of the Decisions view
  /// shows of it and whom it waits on, then each change, whom it waits on
  /// moving included.
  Stream<DecisionEvent> watch(Session session) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.decisions.watch(),
      );

  /// Decision [decisionId], its row's id: a snapshot of version [version],
  /// else its latest, with its blocks, the decision's captures' names and
  /// its thread; then each new entry of the thread and each change to the
  /// captures.
  Stream<DecisionViewEvent> get(
    Session session,
    int decisionId,
    int? version,
  ) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.decisions.get(decisionId, version: version),
  );

  /// The app's Find: the decisions [text] finds, its case aside, in project
  /// [projectId], or in every project without it, or, given chat [chatId],
  /// where that chat's are kept, its project's or, for a chat in no
  /// project, its own (S355), the newest opened first: one whose code or
  /// id [text] is, by its code; any other by the first line that holds it,
  /// in its latest version's question, context and options, then in its
  /// thread's notes, answers and replies.
  Future<List<DecisionMatch>> search(
    Session session,
    String text, {
    int? projectId,
    int? chatId,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.decisions.search(
      text,
      projectId: projectId,
      chatId: chatId,
    ),
  );

  /// The bytes of decision [decisionId]'s capture [name], one of the names
  /// [get] gives.
  Future<ByteData> capture(Session session, int decisionId, String name) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.decisions.capture(decisionId, name),
      );

  /// Your note on decision [decisionId], pinned to [pin] (`q`, an option of
  /// [version], the version you saw, or a capture's name). From a page's
  /// question's element, with that element: the one [path] finds on
  /// [pageVersion], the version of the page you saw, showing [element], at
  /// the page's [address] with its state, and the [words] you selected in
  /// it (S409), null for the whole element. An app built before S64 calls
  /// without them, and one before S409 without [words]. Your [text]'s
  /// [images] are kept with the decision's chat's, as a message's are
  /// (S84); an app built before S84 calls without them. The skills and
  /// files you picked in it, its [chips], reach its agent in that agent's
  /// own form, as a page's note's do (S757); an app built before S757 calls
  /// without them, and its words go as they are. Returns its entry.
  /// With [sendId], the app's id for it, it's taken once (S491): a call of
  /// an id taken before writes nothing, and is answered with that one's
  /// entry, as a chat's send is (S301); an app built before S491 calls
  /// without. An agent's process is refused (§20, Only the app speaks for
  /// you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<DecisionEntry> note(
    Session session,
    int decisionId,
    int version,
    String pin,
    String text, {
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<ChatImage>? images,
    List<MessageChip>? chips,
    QuotedWords? words,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.decisions.note(
        decisionId,
        version: version,
        pin: pin,
        text: text,
        path: path,
        element: element,
        address: address,
        pageVersion: pageVersion,
        words: words,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Your answer to decision [decisionId]: [options] of [version], the
  /// version you saw, with [note] or none, and its [images] and [chips],
  /// kept as a note's are (S84, S757). Returns its entry. One that is
  /// answered takes no
  /// other answer until its agent replies. With [withNotes], as the app
  /// answers on a page (S136), a page's question whose page's notes go
  /// together keeps it with them until Send notes, another answer replacing
  /// it meanwhile; an app built before it calls without, and its answer
  /// goes at once. With [sendId], it's taken once, as [this.note] is
  /// (S491). An agent's process is refused (§20, Only the app speaks for
  /// you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<DecisionEntry> answer(
    Session session,
    int decisionId,
    int version,
    List<String> options,
    String? note, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    bool? withNotes,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.decisions.answer(
        decisionId,
        version: version,
        options: options,
        note: note,
        images: images ?? const [],
        chips: chips ?? const [],
        withNotes: withNotes ?? false,
        sendId: sendId,
      ),
    );
  });

  /// Deletes your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S81), or
  /// your answer while it waits with them (S136). An agent's process is
  /// refused (§20, Only the app speaks for you).
  Future<void> delete(Session session, int decisionId, String note) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.decisions.delete(decisionId, note);
      });

  /// Edits your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S136): its
  /// words [text], its [images] and its [chips] (S757) in place of the
  /// note's. Returns the edit's entry. With [sendId], the app's id for it,
  /// it's taken once
  /// (S497): a call of an id taken before changes nothing, and is answered
  /// with the edit that one made, as [this.note]'s is (S491); an app built
  /// before S497 calls without. An agent's process is refused (§20, Only
  /// the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<DecisionEntry> edit(
    Session session,
    int decisionId,
    String note,
    String text, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.decisions.edit(
        decisionId,
        note,
        text: text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Clears decision [decisionId]'s mark for a reply you haven't seen, and
  /// with [version], the version the app showed you, keeps the newest you've
  /// seen on its row, never moved back. With [upTo], the number of the latest
  /// entry of its thread the app had drawn, as 5 for `n5`, 0 for none, a
  /// reply that came since keeps the mark (S830). An app built before either
  /// calls without it.
  Future<void> seen(
    Session session,
    int decisionId, {
    int? version,
    int? upTo,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () =>
        RuddrServices.decisions.seen(decisionId, version: version, upTo: upTo),
  );
}
