import 'package:serverpod/serverpod.dart';

import '../chats/box_drafts.dart' show draftTyped;
import '../decisions/decision_service.dart' show FirstNote;
import '../generated/protocol.dart';
import '../services.dart';

/// The issues of a project's repository on GitHub (S569; github.md, *Pull
/// requests, Collaborators*): an issue a PR closes at a glance, read as
/// your gh login, and your reply to it, kept as a draft until Post sends
/// it, as Post alone writes to GitHub (AGENTS.md, *GitHub*); and its open
/// issues, as its Issues view lists them, from the server's copy of them
/// (S579; github.md, *Issues*), Find over it, and Start, which gives one
/// to a chat. Errors are [AgentException]s.
///
/// **An issue's repository** (S709): [watch], [reply], [discardReply],
/// [replyFromBox], [postSheet], [post], [open], [seen], [setDraft] and
/// [askDraft] take its `owner/name`, as the row of what you haven't posted
/// names it (`unposted.watch`), so one of a repository the project left, by
/// your pick of the other, still opens, posts and goes. With none, it's the
/// repository the project reads now.
///
/// **A PR's Conversation** takes the same calls by the PR's number, as GitHub
/// numbers both alike (A784): [watch], [reply], [discardReply],
/// [replyFromBox], [postSheet], [post] and [setDraft]. A note there is its
/// review's (`pages.note`, `reviews.draftOnLines`), never an issue's page's.
class IssuesEndpoint extends Endpoint {
  /// Every call takes a token (S446; SPEC §15), as Serverpod's dispatch
  /// checks it: yours, a paired app's, which each call checks
  /// ([OwnerVoice]), or an agent's own, which each one refuses.
  @override
  bool get requireLogin => true;

  /// Project [projectId]'s issue [number] at a glance: as GitHub has it,
  /// its head, its opening post and its comments, from the server's copy at
  /// once where that holds it, read again behind it, then every minute and as
  /// the PRs' lanes find it moved (S986), with your reply
  /// waiting for Post, then again each time either moves. It ends once the
  /// project reads another repository on GitHub (S673), whose issue
  /// [number] it is when opened again. A project with no repository on
  /// GitHub, or a first read GitHub refused, is an error on the stream.
  /// Given its [repository], it stays on that one's, and doesn't end as the
  /// project moves.
  Stream<IssueGlance> watch(
    Session session,
    int projectId,
    int number, {
    String? repository,
  }) => RuddrServices.ownerVoice.checkedStream(
    session,
    () => RuddrServices.reviews.issue(
      projectId,
      number,
      repository: repository,
    ),
  );

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, for every device: in place of one that stands, as your edit
  /// of it, or with [joins] under it, a blank line between, as another comment
  /// (A620), which adds nothing sent again, as after an answer that was lost.
  /// An app from before A620 says neither, and its words take the place.
  /// Nothing reaches GitHub until Post. Blank words are refused. An agent's
  /// process is refused.
  /// Taken, it empties what it was written in (A784): the issue's own box, of
  /// the draft it [takes], by its number, one written since on another device
  /// staying; or the [box] that edits the reply where it waits (S748;
  /// `drafts.set`). From an app before A784, which names neither, both stay, for
  /// it to clear itself.
  /// It answers [words] as they were kept, as GitHub gets them, without what
  /// they joined: [post] is asked by them (A804). Never null: an app reads so a
  /// server from before, which answers nothing.
  Future<String?> reply(
    Session session,
    int projectId,
    int number,
    String words, {
    String? repository,
    bool? joins,
    DraftPlace? box,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(
    session,
    () => RuddrServices.sentFrom(
      box,
      null,
      () => RuddrServices.reviews.replyToIssue(
        projectId,
        number,
        words,
        repository: repository,
        joins: joins ?? false,
        takes: takes,
      ),
    ),
  );

  /// The words left on the Reply side of project [projectId]'s issue
  /// [number]'s box become your reply to it, its one draft, and leave the
  /// box (S709): what Post's sheet then reads, for an unposted row whose
  /// words are still in the box ([UnpostedRow.inBox]). With none there and a
  /// reply waiting, that one stays; with neither, it's refused. An agent's
  /// process is refused.
  Future<void> replyFromBox(
    Session session,
    int projectId,
    int number, {
    String? repository,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.replyToIssueFromBox(
      projectId,
      number,
      repository: repository,
    );
  });

  /// Discards your reply to project [projectId]'s issue [number]: it never
  /// reaches GitHub. An agent's process is refused.
  Future<void> discardReply(
    Session session,
    int projectId,
    int number, {
    String? repository,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.discardIssueReply(
      projectId,
      number,
      repository: repository,
    );
  });

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens: as whom it's sent, to which repository, whom
  /// GitHub notifies, the issue's author and those who commented, never
  /// you, and its words. With no reply waiting, it's refused.
  Future<IssuePostSheet> postSheet(
    Session session,
    int projectId,
    int number, {
    String? repository,
  }) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.issuePostSheet(
      projectId,
      number,
      repository: repository,
    ),
  );

  /// Post, on your click on its sheet: your reply to project [projectId]'s
  /// issue [number] goes to GitHub as your comment on it, once, while it
  /// reads [words], the sheet's; then no draft stands, and the issue's
  /// glance reads it among its comments. One GitHub refuses, or whose
  /// words moved since the sheet read them, stays your draft, refused in
  /// GitHub's words or the server's. An agent's process is refused.
  Future<void> post(
    Session session,
    int projectId,
    int number,
    String words, {
    String? repository,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.postIssueReply(
      projectId,
      number,
      words: words,
      repository: repository,
    );
  });

  /// Project [projectId]'s open issues: a snapshot of the server's copy,
  /// with each tab's look, then each row as it changes, comes or goes, a
  /// look as a device moves one, and a reach as each read of GitHub ends.
  /// It reads GitHub as it opens and while it's open, as the PRs are read
  /// (github.md, *Reads and refresh*). With GitHub out of reach, the copy
  /// streams as it is, after a restart too. A project with no repository
  /// on GitHub, or none you can read, is an error on the stream, as the
  /// PRs'.
  Stream<IssuesEvent> watchOpen(Session session, int projectId) =>
      RuddrServices.ownerVoice.checkedStream(
        session,
        () => RuddrServices.reviews.openIssues(projectId),
      );

  /// You left [tab] of project [projectId]'s Issues view, having been shown
  /// what came up to [upTo], the latest `othersAt` among the rows it showed:
  /// its look moves there, never back, for every device
  /// ([IssuesEventKind.looked]). An agent's process is refused.
  Future<void> lookedAt(
    Session session,
    int projectId,
    IssueTab tab,
    DateTime upTo,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.lookedAtIssues(projectId, tab, upTo);
  });

  /// Find, in [tab] of project [projectId]'s Issues view, as [findAll] looks
  /// for [words], for an app built before S1020: the tab's issues alone, the
  /// latest first, each with where it matched as that app can draw it, since it
  /// leaves out one matched somewhere it doesn't know. Who answered goes as
  /// their comment; who it's assigned to, a pull request and a chat go as its
  /// title, for which its row says nothing.
  Future<List<IssueFound>> find(
    Session session,
    int projectId,
    IssueTab tab,
    String words,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.findIssues(projectId, tab, words),
  );

  /// Find, in [tab] of project [projectId]'s Issues view (S1020): the issues of
  /// the copy that hold each of [words] by itself, whatever its case or its
  /// accents, those in quotes as they stand: in their number, title, author,
  /// labels, text and comments, who answered, who they're assigned to, the
  /// numbers of the open pull requests that close them, and the names of the
  /// chats on them. Each says where it matched that its row doesn't show: in the
  /// one text that holds all of those words, or else where the first of them is;
  /// beside them, those that match in the other tabs.
  Future<IssuesFound> findAll(
    Session session,
    int projectId,
    IssueTab tab,
    String words,
  ) => RuddrServices.ownerVoice.checked(
    session,
    () => RuddrServices.reviews.findAllIssues(projectId, tab, words),
  );

  /// Start, given to one of the project's chats: chat [chatId] gets one
  /// message as yours, [ask] as the box has it, then the issue's number,
  /// its address and its text as it stands, and the issue is linked to
  /// that chat. Your notes on the issue's page go with it (S591), and the
  /// page is that chat's. Nothing is written on GitHub. An issue already
  /// linked to another chat is refused (`invalid`, naming that chat). With
  /// the app's [sendId] for it, its message goes once: the same Start again
  /// answers as the first did. The skills, commands and files you picked in
  /// [ask], its [chips], reach that chat's agent in its own form, as a
  /// message's do (S757); an app built before S757 names none, and its words
  /// go as they are. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  Future<void> giveTo(
    Session session,
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<MessageChip>? chips,
    String? sendId,
    DraftPlace? box,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.giveIssueTo(
        projectId,
        number,
        chatId,
        ask,
        chips: chips ?? const [],
        sendId: sendId,
      ),
    );
  });

  /// Start on New coordinator: launches [request] as `agents.launch` takes
  /// it, its role, agent, model and effort as the card picked them, with
  /// [LaunchRequest.task] holding the box's ask, and [LaunchRequest.chips]
  /// what you picked in it (S757). The server sets the folder
  /// (the project's), the name (the issue's title) and the task (the
  /// message [giveTo] sends, made from that ask), and links the issue to
  /// the new chat. The new chat comes on `chats.watch`, and the row's
  /// `chatId` on [watchOpen]. An agent's process is refused.
  ///
  /// With an [element], it starts with your first note on the issue (S591),
  /// as [noteTo] takes one: [text] on [element] and [words], with [images],
  /// [chips] and [draft]. The chat, its link and the note are kept
  /// together, or none is. With the app's [sendId] for it, it starts once,
  /// and the new chat's row carries that id, as `agents.launch`'s does: the
  /// same Start again starts nothing.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`), and the
  /// issue's own of the draft its note [takes], as [noteTo]'s.
  Future<void> startCoordinator(
    Session session,
    int projectId,
    int number,
    LaunchRequest request, {
    String? element,
    String? text,
    QuotedWords? words,
    List<ChatImage>? images,
    List<MessageChip>? chips,
    bool? draft,
    String? sendId,
    DraftPlace? box,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.startIssueCoordinator(
        projectId,
        number,
        request,
        note: element == null
            ? null
            : FirstNote(
                element: element,
                text: text ?? '',
                words: words,
                images: images ?? const [],
                chips: chips ?? const [],
                draft: draft ?? false,
                takes: takes,
              ),
        sendId: sendId,
      ),
    );
  });

  /// Undo of [giveTo], [noteTo] or [startCoordinator]: the issue is linked
  /// to no chat, its page is held by none (S591), and the message stays
  /// sent. A coordinator [startCoordinator] started for it is stopped and
  /// its chat deleted, with the first note it started with. An agent's
  /// process is refused.
  Future<void> takeBack(Session session, int projectId, int number) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.reviews.takeIssueBack(projectId, number);
      });

  /// Project [projectId]'s issue [number]'s page (S591; github.md, *An
  /// issue, opened*), its kind [PageKind.issue]: the one it has, or a new
  /// one, held by no chat, its `chatId` 0, until Start or [noteTo] gives
  /// the issue to one. Its notes, writes and thread are `pages`' own calls'.
  /// An agent's process is refused.
  Future<Page> open(
    Session session,
    int projectId,
    int number, {
    String? repository,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.openIssue(
      projectId,
      number,
      repository: repository,
    );
  });

  /// Your first note on project [projectId]'s issue [number], and chat
  /// [chatId], which answers it (S591): [text] on [element], `post`,
  /// `comment-<GitHub's id>` or `issue`, on the [words] you selected in it,
  /// kept on the issue's page, and the issue given to that chat as [giveTo]
  /// gives it, the note in its message. With [draft], it's Draft reply, as
  /// [askDraft]'s. With the app's [sendId] for it, it's taken once. Refused
  /// (`invalid`) once a chat holds the page: `pages.note` takes it then.
  /// Returns the note's entry. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`), and one
  /// on the whole issue the issue's own, of the draft it [takes], as
  /// `pages.note` says.
  Future<PageEntry> noteTo(
    Session session,
    int projectId,
    int number,
    int chatId,
    String element,
    String text, {
    QuotedWords? words,
    List<ChatImage>? images,
    List<MessageChip>? chips,
    bool? draft,
    String? sendId,
    DraftPlace? box,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.noteIssueTo(
        projectId,
        number,
        chatId,
        FirstNote(
          element: element,
          text: text,
          words: words,
          images: images ?? const [],
          chips: chips ?? const [],
          draft: draft ?? false,
          takes: takes,
        ),
        sendId: sendId,
      ),
    );
  });

  /// Draft reply on project [projectId]'s issue [number] (S591): asks its
  /// agent for your reply on GitHub, with your [text], which may be blank,
  /// in note [note]'s thread, or, with none, in a new note on the whole
  /// issue. What it drafts is the glance's `reply`, in place of one that
  /// waits, which the ask names: there's never a second. Its [chips] go as
  /// a page's note's do (S757). With the app's [sendId] for it, it's taken
  /// once. Returns its entry. An agent's process is refused.
  /// Taken, it empties the [box] it was written in (S748; `drafts.set`).
  /// One in a new note empties the issue's own box of the draft it [takes], but
  /// where it [keepsDraft], as `pages.note` says.
  Future<PageEntry> askDraft(
    Session session,
    int projectId,
    int number,
    String? note,
    String text, {
    List<MessageChip>? chips,
    String? repository,
    String? sendId,
    DraftPlace? box,
    bool? keepsDraft,
    int? takes,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.sentFrom(
      box,
      sendId,
      () => RuddrServices.reviews.askIssueDraft(
        projectId,
        number,
        note,
        text,
        chips: chips ?? const [],
        repository: repository,
        sendId: sendId,
        keepsDraft: keepsDraft ?? false,
        takes: takes,
      ),
    );
  });

  /// You've read project [projectId]'s issue [number] up to [upTo], its
  /// post's id or a comment's (S591): its glance's `seenUpTo` moves there,
  /// never back, for every device. An agent's process is refused.
  Future<void> seen(
    Session session,
    int projectId,
    int number,
    int upTo, {
    String? repository,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.reviews.seenIssue(
      projectId,
      number,
      upTo,
      repository: repository,
    );
  });

  /// Replaces the words in project [projectId]'s issue [number]'s box with
  /// [text] (S591), as `chats.setDraft` does a chat's: kept for every
  /// device and through a restart, the last write winning, empty text
  /// clearing it. [note] says their side: true for the box's Note, to your
  /// agent, false for its Comment, on GitHub. Its [images], [chips] and
  /// [extra] are as `chat.setDraft` takes them (S748), and [typedAgo],
  /// [typedOver] and [write] too. Returns the draft stored, numbered, which each glance is
  /// told, or the one that stands. An agent's process is refused.
  Future<ChatDraft> setDraft(
    Session session,
    int projectId,
    int number,
    String text, {
    bool? note,
    String? repository,
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    Duration? typedAgo,
    int? typedOver,
    DraftWrite? write,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.reviews.setIssueDraft(
      projectId,
      number,
      text,
      note: note ?? false,
      repository: repository,
      images: images,
      chips: chips,
      extra: extra,
      typed: draftTyped(typedAgo, typedOver, write),
    );
  });
}
