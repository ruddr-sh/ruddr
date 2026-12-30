import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../refusals.dart';
import '../services.dart';

/// The chats' state (quiet.md, The state; design page 8; SPEC §20): the
/// agents' CLI writes its items, sets and drops its blocks, answers your
/// questions on them and reads it back, each call carrying the calling
/// agent's token, from its RUDDR_TOKEN, and acting in that chat; the app
/// follows a chat's state, asks on its blocks and marks what it showed
/// you. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`. Since round 3 (S367; state-r3/p1 A), a team's chat's
/// agent writes its headline alone, Ruddr its items from its units: its
/// `setBlock` of any other block, `item`, `next`, `done` and `drop` are
/// `invalid`, saying so.
class StateEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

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

  /// `ruddr state item`: a new version of the caller's item [block] from
  /// [markdown], in progress: a [kind] feature or fix named [title], with
  /// no steps or stage; [who] replaces the members on it, and it waits on
  /// decision [waits], as `sync/p3`. A later write leaves out what stays.
  /// Returns the CLI's line, as `conflict · v6`.
  Future<String> item(
    Session session,
    String token,
    String block,
    StateItemKind? kind,
    String? title,
    List<String>? who,
    String? waits,
    String markdown,
  ) => RuddrServices.state.item(
    token,
    block,
    kind: kind,
    title: title,
    who: who,
    waits: waits,
    markdown: markdown,
  );

  /// `ruddr state done`: moves the caller's feature or fix [block] to done
  /// with its last [line]. Returns the CLI's line, as `retry · done`.
  Future<String> done(
    Session session,
    String token,
    String block,
    String line,
  ) => RuddrServices.state.done(token, block, line);

  /// `ruddr state next`: puts the caller's item [block] up next, a [kind]
  /// feature or fix named [title], with its [line]. Returns the CLI's
  /// line, as `schema · next`.
  Future<String> next(
    Session session,
    String token,
    String block,
    StateItemKind kind,
    String title,
    String line,
  ) => RuddrServices.state.next(
    token,
    block,
    kind: kind,
    title: title,
    line: line,
  );

  /// `ruddr state fact`: sets the caller's fact [block] of the routine,
  /// its [label] and its [value]. Returns the CLI's line, as
  /// `release · v3`.
  Future<String> fact(
    Session session,
    String token,
    String block,
    String label,
    String value,
  ) => RuddrServices.state.fact(token, block, label, value);

  /// `ruddr state flag`: flags nothing since round 3 (S367; state-r3/p4
  /// A), and says flags are retired, as an `invalid` [AgentException].
  Future<String> flag(
    Session session,
    String token,
    String block,
    String title,
    String line,
  ) => RuddrServices.state.flag(token, block, title, line);

  /// `ruddr state drop`: drops the caller's block [block] with its last
  /// [line], under Done until you clear it; a fact or a flag goes out of
  /// the panel, and needs no [line]. Returns the CLI's line, as
  /// `s24 · dropped`.
  Future<String> drop(
    Session session,
    String token,
    String block,
    String? line,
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
  /// agent; [watch] tells the block with it. Its [images] are kept with
  /// the chat's, as a note's are (S192); an app built before S192 calls
  /// without them. Its [chips] reach its agent in that agent's own form
  /// (S757); an app built before S757 calls without them, and its words go
  /// as they are. Returns the entry. With [sendId], the app's id for it,
  /// it's taken once (S497): a call of an id taken before writes nothing,
  /// and is answered with that one's entry, as a note's is (S491); an app
  /// built before S497 calls without. An agent's process is refused (§20,
  /// Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<StateEntry> ask(
    Session session,
    int chatId,
    String block,
    String text, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.state.ask(
        chatId,
        block,
        text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Chat [chatId]'s state: a snapshot of its items, each with what
  /// changed on it since you read it, and of when you last read it whole,
  /// then each item changed or read, each one gone and each move of the
  /// mark. Each item as a chat's model holds it, [block] reading one
  /// whole (S193).
  Stream<StateEvent> watch(Session session, int chatId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.state.watch(chatId),
      );

  /// Chat [chatId]'s block [block] whole (S154): every line and its
  /// thread, read as the State panel opens it; a chat's model holds its
  /// newest line alone. `notFound` for no such block.
  Future<StateBlockView> block(
    Session session,
    int chatId,
    String block,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () async =>
        await RuddrServices.state.blockOf(chatId, block) ??
        (throw refusal(
          AgentErrorKind.notFound,
          'chat $chatId has no block $block',
          says: 'This is no longer in its state.',
        )),
  );

  /// The units of the last week that chat [chatId]'s state left out, for an
  /// app that takes the recent ones alone (S924; `chats.watchModels`,
  /// `recentUnits`): each with its steps, as its state's are, in the order
  /// they were added. Asked as the State panel opens, where the state says
  /// there are any ([ChatState.earlierUnits]). One the state held may be
  /// among them, its day over since; none for a chat with no team.
  Future<List<StateUnit>> earlierUnits(Session session, int chatId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.state.earlierUnits(chatId),
      );

  /// Mark all read: marks chat [chatId]'s state read up to [at], the time
  /// of the newest version the app showed you, as [watch] gave it, on every
  /// device; never moved back. With [opened], an app's call from before
  /// S102 as the state opens or the chat's first shows in it, it's also a
  /// time you opened it (S87; `ruddr savings`); an app built before
  /// [opened] calls without it, and logs no open. Without it, the items
  /// it reads count in the chat's latest open ([StateEndpoint.opened]).
  Future<void> seen(
    Session session,
    int chatId,
    DateTime at, {
    bool? opened,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.state.seen(chatId, at, opened: opened ?? false),
  );

  /// Chat [chatId]'s state opened, as its panel opens (S102; state.md,
  /// Reading what's new): a time you opened it (S87; `ruddr savings`),
  /// which reads nothing; the items you read after it, by ✓, a rest, a
  /// click or Mark all read, count as read in it until the next.
  Future<void> opened(Session session, int chatId) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.state.opened(chatId),
      );

  /// Reads chat [chatId]'s item [block] up to [version], the version the
  /// app showed you, by ✓ on its row, a rest on it or a click on it, on
  /// every device; never moved back. One done and read in a chat with no
  /// team leaves the list, its history kept (S367): a second read marks
  /// nothing more. Errors are [AgentException]s: `notFound` for no such
  /// item, or a [version] it doesn't have.
  Future<void> read(Session session, int chatId, String block, int version) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.state.read(chatId, block, version),
      );

  /// You closed chat [chatId]'s State panel at [at], on this device (S367;
  /// state.md, Today and Next: a dashed line marks it, on either device):
  /// kept for every device, never moved back, and told to [watch]'s
  /// watchers as it moves.
  Future<void> closed(Session session, int chatId, DateTime at) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.state.closed(chatId, at),
      );
}
