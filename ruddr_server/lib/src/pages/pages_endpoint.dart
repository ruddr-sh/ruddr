import 'dart:typed_data';

import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import 'markdown_page.dart';

/// The pages (SPEC §25; decisions.md, A page in the app): the agents' CLI
/// opens and publishes them and answers and resolves your notes, each call
/// carrying the calling agent's token, from its RUDDR_TOKEN, and acting in
/// that chat's project; your notes reach it typed in, as lines of a
/// `<ruddr-watch>` message (S157). The app follows the pages, reads their
/// versions, files and threads, and writes your notes and what you've
/// seen and read. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`.
class PagesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each of yours checks
  /// ([OwnerVoice]), or an agent's own, which each of its checks too.
  @override
  bool get requireLogin => true;

  /// `ruddr page open`: puts the page at [file], an absolute path in the
  /// caller's folder, on its chat under [topic]. Returns the CLI's line, as
  /// `decisions · page · v1`.
  Future<String> open(
    Session session,
    String token,
    String file,
    String topic,
  ) => RuddrServices.pages.open(token, file: file, topic: topic);

  /// `ruddr page new`: writes `<topic>.html` in the caller's folder from
  /// the kit's template, the kit's base baked in ahead of its live link
  /// (S208). Returns the CLI's line: the file's path.
  Future<String> create(Session session, String token, String topic) =>
      RuddrServices.pages.create(token, topic: topic);

  /// `ruddr page shot` (L305): shoots the state at [address],
  /// `#<section>-<state>`, of the caller's project's page on [topic], or of
  /// the [file] it names, an absolute path in its repository: its drawing,
  /// or the element at [on] in its section, alone at the size and theme of
  /// the app's capture at [capture], an absolute path, as its record beside
  /// it says, written as PNG to [out], an absolute path, else beside the
  /// capture. Returns the CLI's line: the shot's path, its state, size and
  /// theme, and where they came from.
  Future<String> shot(
    Session session,
    String token,
    String address,
    String capture, {
    String? topic,
    String? file,
    String? on,
    String? out,
  }) => RuddrServices.pages.shot(
    token,
    address: address,
    capture: capture,
    topic: topic,
    file: file,
    on: on,
    out: out,
  );

  /// The kit a page links live at [kitAddress] (S208), which the app
  /// answers that address with wherever it shows a page. An app that
  /// [hasLetters] of its own for it says so (A633); one from before that
  /// finds them at Google, until 1.1.0 is the oldest app left
  /// ([withGooglesLetters]).
  Future<String> kit(Session session, {bool? hasLetters}) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => hasLetters ?? false
            ? kitStyle
            : withGooglesLetters(kitStyle, isPage: false),
      );

  /// `ruddr page publish`: the next version of the caller's page on
  /// [topic], resolving the notes it [answers]. Returns the CLI's line, as
  /// `decisions · v2 · resolved n3 · opened p9`.
  Future<String> publish(
    Session session,
    String token,
    String topic,
    List<String> answers,
  ) => RuddrServices.pages.publish(token, topic: topic, answers: answers);

  /// `ruddr page publish --decision` (S181): publishes as [publish] does,
  /// with [decision], its question's Markdown, opened in the same write:
  /// both or neither. The question waits for you, of [several] choices or
  /// one, pinned to the page at [pageAt], on [pageOn] and from [fromNote],
  /// as `decision open`'s are. A call of its own, so a publish with no
  /// question sends what it always has. Returns the CLI's line, as
  /// `decisions · v2 · resolved n3 · opened p9`.
  Future<String> publishWithDecision(
    Session session,
    String token,
    String topic,
    List<String> answers,
    String decision, {
    bool? several,
    String? pageAt,
    String? pageOn,
    String? fromNote,
  }) => RuddrServices.pages.publish(
    token,
    topic: topic,
    answers: answers,
    decision: decision,
    several: several ?? false,
    pageAt: pageAt,
    pageOn: pageOn,
    fromNote: fromNote,
  );

  /// `ruddr page drop`: takes the caller's chat's page on [topic], opened
  /// by mistake, off its chat, and withdraws its open questions (S83).
  /// Returns the CLI's line, as `picker-r2 · dropped · withdrew p1 p2`.
  Future<String> drop(Session session, String token, String topic) =>
      RuddrServices.pages.drop(token, topic: topic);

  /// `ruddr note reply`: answers [note], as `decisions/n3`, in its thread
  /// with [markdown]. Returns the reply's id, as `decisions/n4`.
  Future<String> reply(
    Session session,
    String token,
    String note,
    String markdown,
  ) => RuddrServices.pages.reply(token, note, markdown);

  /// `ruddr note draft`: drafts your reply for GitHub in [note]'s thread,
  /// as `pr-rocket-sled-7/n3`, with [markdown], on a PR's review (S258),
  /// which only your Post review sends. Returns the draft's full id. On an
  /// issue's note, as `issue-harbor-5/n3`, it's your one reply on the issue
  /// (S591), which only your Post reply sends. Returns the note's full id.
  Future<String> draft(
    Session session,
    String token,
    String note,
    String markdown,
  ) => RuddrServices.pages.draft(token, note, markdown);

  /// `ruddr note open`: opens the caller's own note on its review [topic]
  /// (S333), [markdown], on [on]: a file's lines, as
  /// `lib/picker.dart:58-60`, at the commit [at] names, the review's head
  /// with none, or `review` for the review itself. Returns its full id, as
  /// `review-picker/n5`.
  Future<String> openNote(
    Session session,
    String token,
    String topic,
    String on,
    String markdown, {
    String? at,
  }) => RuddrServices.pages.openNote(
    token,
    topic,
    on: on,
    at: at,
    markdown: markdown,
  );

  /// `ruddr note show`: [note]'s thread, on the caller's page, review or
  /// decision, as `pr-rocket-sled-7/n3` or `shell/p8/n1` (S979): what it's on,
  /// each message with whose it is and when, and its draft for GitHub as it
  /// stands, with the agent's own from before your edit.
  Future<String> showNote(Session session, String token, String note) =>
      RuddrServices.pages.showNote(token, note);

  /// `ruddr note ls`: the threads of the caller's page or review on [topic],
  /// a line each (S979): what each is on, whose turn it is and its draft.
  Future<String> listNotes(Session session, String token, String topic) =>
      RuddrServices.pages.listNotes(token, topic);

  /// `ruddr note resolve`: resolves [note], as `decisions/n3`, with no
  /// change. Returns the CLI's line, as `decisions/n3 · resolved`.
  Future<String> resolve(Session session, String token, String note) =>
      RuddrServices.pages.resolve(token, note);

  /// Resolves your [note], as `n3`, on page [pageId], from its card's head
  /// in the app (L117): the resolve its agent's [resolve] makes, marked
  /// yours, so that its thread reads resolved until you write in it again.
  /// Returns its entry. An agent's process is refused (§20, Only the app
  /// speaks for you).
  ///
  /// With [sendId], the app's id for it, it's taken once and its entry
  /// carries it (S714): a Resolve of an id taken before closes nothing more
  /// and is answered with that entry, though you wrote in the thread again
  /// since; an app built before S714 calls without.
  Future<PageEntry> resolveNote(
    Session session,
    int pageId,
    String note, {
    String? sendId,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.pages.resolveYours(pageId, note, sendId: sendId);
  });

  /// Every page's pointer row, then each change. With [holdsNone], as an
  /// app since S567 sends it, a review no chat holds is among them, its
  /// `chatId` 0; an app before it is sent none. With [issues], as an app
  /// since S591 sends it, so are the issues' pages ([PageKind.issue]).
  Stream<PageEvent> watch(Session session, {bool? holdsNone, bool? issues}) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.pages.watch(
          holdsNone: holdsNone ?? false,
          issues: issues ?? false,
        ),
      );

  /// The bytes of image [imageId] of a note on page [pageId] (S567),
  /// wherever they're kept: with the chat that holds it, or the review's
  /// own while no chat does; `notFound` for none.
  Future<ByteData> image(Session session, int pageId, String imageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        return RuddrServices.pages.image(pageId, imageId);
      });

  /// Page [pageId], its row's id: a snapshot of version [version], else its
  /// latest, with its files and its thread; then each new entry of the
  /// thread and each version published.
  Stream<PageViewEvent> get(Session session, int pageId, int? version) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.pages.get(pageId, version: version),
      );

  /// The bytes of [path], one of the files version [version] of page
  /// [pageId] keeps, its letters as [kit] has them, by whether the app
  /// [hasLetters] of its own (A633).
  Future<ByteData> file(
    Session session,
    int pageId,
    int version,
    String path, {
    bool? hasLetters,
  }) => RuddrServices.ownerVoice.checked(session, () async {
    final file = await RuddrServices.pages.file(pageId, version, path);
    if (hasLetters ?? false) return file;
    return ByteData.sublistView(
      lettersFound(path, Uint8List.sublistView(file), withGooglesLetters),
    );
  });

  /// The part from byte [first] to byte [last] of the file [file] gives,
  /// or to its end with no [last], or its [last] bytes with no [first]
  /// (L557), for a video a page plays on from where you click: at most
  /// 1 MiB, the rest asked again from there; null for a page drawn as it's
  /// asked for, which comes whole.
  Future<PageFilePart?> filePart(
    Session session,
    int pageId,
    int version,
    String path,
    int? first,
    int? last,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.pages.filePart(pageId, version, path, (
      first: first,
      last: last,
    )),
  );

  /// Version [version] of page [pageId] pictured in the app's [dark] or
  /// light theme, its top at 1,280 by 800 as WebP (S93): taken as the
  /// version was opened or published, or now for a version from before,
  /// so it may take some seconds; null for one that can't be pictured.
  Future<ByteData?> picture(
    Session session,
    int pageId,
    int version,
    bool dark,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.pages.picture(pageId, version, dark: dark),
  );

  /// The style your lists of pages take on the [phone] or the desktop
  /// (S93): the one you left them in, a list until you choose another.
  Future<PagesStyle> style(Session session, bool phone) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.pages.style(phone: phone),
      );

  /// Keeps [style] as the one your lists of pages take on the [phone] or
  /// the desktop (S93), through a restart.
  Future<void> setStyle(Session session, bool phone, PagesStyle style) =>
      RuddrServices.ownerVoice.checked(
        session,
        () => RuddrServices.pages.setStyle(phone: phone, style: style),
      );

  /// A block of a Markdown page drawn again as the page draws it (S408;
  /// docs.md, Read, Edit, Markdown): [markdown], the page's whole file with
  /// your changes, and of it what your block's lines, [from] to [to], from
  /// 1, became, naming their lines: each block starting among them; a list
  /// among them whole, but for an [item] you edited, a list's item at any
  /// depth (S423), whose list stands as its items, as where a list or an
  /// item starts before them or goes on past them; null for none there.
  /// For a block closed after an edit to stand in its place, as an app from
  /// before A758 asks, 1.0.0 the oldest: one since types in the page itself.
  Future<String?> block(
    Session session,
    String markdown,
    int from,
    int to,
    bool item,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => markdownBlock(markdown, from: from, to: to, item: item),
  );

  /// Saves your [changes] to page [pageId]'s Markdown file, made on its
  /// version [version], as Save does where you read it (S408): its file
  /// written once as the page's next version, a change whose lines its
  /// agent changed since left out, and its chat's agent told. Returns the
  /// version, and the changes that saved and those that didn't. An agent's
  /// process is refused (§20, Only the app speaks for you).
  Future<MarkdownSaved> save(
    Session session,
    int pageId,
    int version,
    List<MarkdownChange> changes,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.pages.save(
      pageId,
      version: version,
      changes: changes,
    );
  });

  /// Your note on page [pageId]'s element: the one [path] finds on
  /// [version], the version you saw, showing [element], at the page's
  /// [address] with its state, null for none; your [text], with its
  /// [images], kept with the page's chat's, as a message's are (S84); an
  /// app built before S84 calls without them. Its [chips], the skills and
  /// files you picked in [text], reach the page's agent in its own form
  /// (S230). On the [words] you selected in the element (S409; docs.md, A
  /// note on words), its agent's line quotes them; null for the whole
  /// element, as an app built before S409 calls. Returns its entry. With
  /// [sendId], the app's id for it, it's taken once (S491): a call of an id
  /// taken before writes nothing, and is answered with that one's entry, as
  /// a chat's send is (S301); an app built before S491 calls without. An
  /// agent's process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// One on a whole issue empties that issue's own box, but where it
  /// [keepsDraft], as one that waited for the server does (A622): you may have
  /// written there since. An app built before A622 never says so. Else it
  /// [takes] the draft of that number, as the device that sent it knew the box,
  /// and one written since on another stays (S832); from an app before that, the
  /// one that stands. One on a PR's review itself that [takes] a draft is from
  /// the box at the foot of its PR's Conversation, and takes that one (A784).
  Future<PageEntry> note(
    Session session,
    int pageId,
    int version,
    String path,
    String element,
    String? address,
    String text, {
    List<ChatImage>? images,
    List<MessageChip>? chips,
    QuotedWords? words,
    String? sendId,
    DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.pages.note(
        pageId,
        version: version,
        path: path,
        element: element,
        address: address,
        words: words,
        text: text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
        keepsDraft: keepsDraft ?? false,
        takes: takes,
      ),
    );
  });

  /// Your [text] in [note]'s thread on page [pageId], with its [images]
  /// (S84), its [chips] (S230) and its [sendId] (S491), as [note] takes
  /// them. Returns its entry. An agent's process is refused (§20, Only the
  /// app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> write(
    Session session,
    int pageId,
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
      () => RuddrServices.pages.write(
        pageId,
        note,
        text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Sets how your notes on page [pageId] and its questions reach its
  /// agent (S81): [notes] together keeps them until [sendNotes]; at once
  /// sends what waits. An agent's process is refused (§20, Only the app
  /// speaks for you).
  Future<void> setNotes(Session session, int pageId, PageNotes notes) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.pages.setNotes(pageId, notes);
      });

  /// Keeps [line] as what goes after your notes on page [pageId], a review's
  /// or an issue's, as they go to an agent with an ask (A675), in the place of
  /// the server's own: empty, none goes. Every device's row has it
  /// ([Page.notesLine]). An agent's process is refused (§20, Only the app
  /// speaks for you).
  Future<void> setNotesLine(Session session, int pageId, String line) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.pages.setNotesLine(pageId, line);
      });

  /// Send notes (S81): what waits of your notes on page [pageId] and its
  /// questions reaches its agent, in one `<ruddr-watch>` line. An agent's
  /// process is refused (§20, Only the app speaks for you).
  Future<void> sendNotes(Session session, int pageId) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.pages.sendNotes(pageId);
      });

  /// Deletes [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S81); a note's writes go with it. An
  /// agent's process is refused (§20, Only the app speaks for you).
  Future<void> delete(Session session, int pageId, String note) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.pages.delete(pageId, note);
      });

  /// Edits [note], a note or a write of yours on page [pageId], as `n3`,
  /// while it waits to be sent (S136): its words [text], its [images] and
  /// the skills and files you picked in it, its [chips] (S230), in place of
  /// the ones it had. Returns the edit's entry. With [sendId], the app's id
  /// for it, it's taken once (S497): a call of an id taken before changes
  /// nothing, and is answered with the edit that one made, as
  /// [this.note]'s is (S491); an app built before S497 calls without. An
  /// agent's process is refused (§20, Only the app speaks for you).
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<PageEntry> edit(
    Session session,
    int pageId,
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
      () => RuddrServices.pages.edit(
        pageId,
        note,
        text,
        images: images ?? const [],
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Clears page [pageId]'s mark for a reply you haven't seen, and with
  /// [version], the version you looked at, keeps the newest you have, never
  /// moved back. With [upTo], the number of the latest entry of its threads
  /// the app had drawn, as 5 for `n5`, 0 for none, its agent's word that came
  /// since keeps the mark (S830).
  Future<void> seen(
    Session session,
    int pageId, {
    int? version,
    int? upTo,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.pages.seen(pageId, version: version, upTo: upTo),
  );

  /// Reads the replies in [note]'s thread on page [pageId], as `n3`, once
  /// its card shows whole, for every device; the page's own mark stays for
  /// [seen]. With [upTo], the number of the latest reply it had drawn, as 5
  /// for `n5`, one that came since is unread still (S830).
  Future<void> read(
    Session session,
    int pageId,
    String note, {
    int? upTo,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.pages.read(pageId, note, upTo: upTo),
  );
}
