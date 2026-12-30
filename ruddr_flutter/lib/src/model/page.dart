import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/message_words.dart'
    show LineRun, lineWordsOf, titleRunsOf;
import 'package:ruddr_client/page_kit.dart' show isMarkdownFile;
import 'package:ruddr_client/standing.dart';

import 'chat.dart';
import 'decision.dart' show topicLabelOf;
import 'project.dart';
import 'quoted_words.dart';
import 'review.dart' show reviewDraftsOf;
import 'shortcuts.dart';
import 'work.dart' show WorkWaits;

/// A page's id: its row's on the server.
extension type const PageId(int value) {}

/// How your notes on a page reach its agent, as the notes' switch in its
/// bar sets it (decisions.md, *A page's notes go together or at once*;
/// S81).
enum PageNotes {
  /// Your notes and writes on it, and your notes on its questions, wait
  /// until you send them, then reach its agent in one turn. An answer goes
  /// at once.
  together,

  /// Each reaches its agent as you write it.
  atOnce,
}

/// The style a list of pages takes (pages.md, *Three styles, one button*),
/// which the server keeps as yours, one for the desktop and one for the
/// phone (S93).
enum PagesStyle {
  /// A row a page, with no picture, as every door's list is.
  list('List'),

  /// Each row led by its page's picture.
  pictures('Pictures'),

  /// The pages' pictures, two a row docked.
  gallery('Gallery');

  const PagesStyle(this.label);

  /// What the style button's tip calls it.
  final String label;

  /// The one the style button turns to from it: list, pictures, gallery,
  /// and back to the list.
  PagesStyle get next => values[(index + 1) % values.length];
}

/// What a page is (S115): its agent's own file, or a review of its chat's
/// branch or a PR, which has no file and no versions, its notes on lines
/// (review.md, *A page of its chat*); or an issue of its project's
/// repository opened in Ruddr, which has neither either, its notes on the
/// words of its posts and comments, and which no list of pages holds
/// (S591; github.md, *An issue, opened*).
enum PageKind { file, review, issue }

/// A page its agent draws (decisions.md, *The agent's pages live in the
/// repo*): a file in its project's repository that `ruddr page open` put on
/// its chat, with its versions and notes in the server's data directory
/// (pages.md, *S52's rule* 1). A page is its project and topic. A review is
/// a page too, of its own [kind] (S115).
@immutable
class AgentPage {
  const AgentPage({
    required this.id,
    required this.project,
    required this.topic,
    required this.chat,
    required this.file,
    required this.latestVersion,
    this.kind = PageKind.file,
    this.openedAt,
    this.seenVersion = 0,
    this.replyUnseen = false,
    this.title,
    this.notes = PageNotes.atOnce,
    this.sentUpTo = 0,
    this.watchedUpTo = 0,
    this.droppedAt,
    this.waitsOnYou,
    this.waitsOnYouSince,
    this.issue,
    this.repository,
    this.reviewRepository,
    this.reviewPull,
    this.notesLine,
  });

  final PageId id;

  /// The project of the chat that opened it.
  final ProjectId project;

  /// Its topic, as its agent named it, as `decisions-page`: its questions
  /// are its project's decisions of this topic.
  final String topic;

  /// The chat whose agent draws it, and answers its notes; null for a
  /// review no chat holds, yours alone until Ask an agent gives it to one
  /// (github-prs/p3 A; S567, whose wire says 0 for it).
  final ChatId? chat;

  /// Its file, by its path from its chat's folder, as
  /// `design/decisions/index.html`.
  final String file;

  /// Whether its file is a Markdown file, which the server draws as a page
  /// (pages.md, *A Markdown file is a page*): its bar names its path.
  bool get markdown => isMarkdownFile(file);

  /// Its latest version's number: 1 as opened, one more each publish; 0
  /// for a review, which has none.
  final int latestVersion;

  /// A file's page, or a review (S115).
  final PageKind kind;

  /// Whether it is a review (S115).
  bool get review => kind == PageKind.review;

  /// Whether it is a review no agent holds, whose Send notes is Ask an agent
  /// (S567).
  bool get unheldReview => review && chat == null;

  /// An issue's page's issue (S591): its number in its project's
  /// repository; null for any other page.
  final int? issue;

  /// An issue's page's repository on GitHub, as `owner/name` in lower case,
  /// whichever its project reads now (S591); null for any other page.
  final String? repository;

  /// A review's repository, by its own name, as `rocket-sled`, and its PR's
  /// number (L752): a local branch's has no number, and a chat's work's and a
  /// team's, which read several folders, neither. Null for any other page, and
  /// from a server that says none.
  final String? reviewRepository;
  final int? reviewPull;

  /// What tells a review from another beside it, its title or its branch the
  /// same (L752): its repository and its PR's number, as `rocket-sled#212`; a
  /// local branch's, its repository alone, as `rocket-sled`. Null for none
  /// ([reviewRepository]).
  String? get reviewName => switch ((reviewRepository, reviewPull)) {
    (final repository?, final pull?) => '$repository#$pull',
    (final repository, _) => repository,
  };

  /// What a line of words calls it: a PR's review by its [reviewName], any
  /// other page by its topic, as a repository alone names no page.
  String get nameLabel =>
      (reviewPull == null ? null : reviewName) ?? topicLabelOf(topic);

  /// The line that goes after your notes on it as they go to an agent with an
  /// ask, a review's or an issue's (A675; github.md, *The box holds the ask*):
  /// what you left there, empty where none goes, else the server's own
  /// ([notesGoLine]). Null for a file's page, and from a server that takes
  /// none of yours.
  final String? notesLine;

  /// When its agent opened it; null for one opened before the server kept
  /// it.
  final DateTime? openedAt;

  /// The newest of its versions the window has shown you, on any device,
  /// up to Seen: 0 for none. It never moves back; what changed after it is
  /// outlined.
  final int seenVersion;

  /// Whether its agent replied in one of its notes since the window last
  /// showed the page to you.
  final bool replyUnseen;

  /// Its latest version's `<title>`, as the server reads it from its
  /// folder: null for none.
  final String? title;

  /// How your notes on it and its questions reach its agent (S81): a page
  /// from a server before S81 takes them at once.
  final PageNotes notes;

  /// The number of the latest of your notes and writes on it that may go to
  /// its agent, as Send notes or a turn of [notes] left it, as 3 for `n3`;
  /// 0 for none.
  final int sentUpTo;

  /// The number of the latest of your notes and writes on it its agent was
  /// given, as 3 for `n3`; 0 for none.
  final int watchedUpTo;

  /// When its agent dropped it, opened by mistake (`ruddr page drop`,
  /// S83): it left its chat's pages and its project's, and takes no notes
  /// from then on, while its card and its lines in the chat still name it.
  /// Null while its chat holds it, and again once `ruddr page open` brings
  /// it back.
  final DateTime? droppedAt;

  /// Whether its agent dropped it ([droppedAt]).
  bool get dropped => droppedAt != null;

  /// A review's: why it waits on you, as its row in Code's Work says it
  /// (A188): its agent asks you to check its work, or answered your note.
  /// Null while nothing waits, and for a file's page.
  final WorkWaits? waitsOnYou;

  /// Since when a review has waited on you ([waitsOnYou]): its agent's
  /// ask, or the oldest answer you haven't read.
  final DateTime? waitsOnYouSince;

  /// Whether your note or write numbered [number] on it waits to be sent,
  /// as the server holds it (S81's `_waits`): its notes go together, it came
  /// after the last Send notes, and its agent wasn't given it.
  bool waits(int number) => waitsToBeSent(
    number,
    together: notes == PageNotes.together,
    sentUpTo: sentUpTo,
    watchedUpTo: watchedUpTo,
  );

  /// Whether [entry], of its thread, is words of yours that wait to go: with
  /// Send notes ([waits]), or, on a review no agent holds, with Ask an agent,
  /// which gives every note no agent was given, its notes going together or at
  /// once (S567). The one rule of what waits: for the button that counts, lists
  /// and sends them (A710), and for what says so of a thread (A715). One that
  /// gives its agent nothing ([PageEntry.givesNothing]) never does.
  bool waitsToGo(PageEntry entry) {
    final number = entryNumberOf(entry.id);
    return entry.yours &&
        !entry.givesNothing &&
        (unheldReview ? number > watchedUpTo : waits(number));
  }

  /// Whether [entry], of its thread, is words of yours that went to its agent,
  /// which wasn't given them yet (L96): they don't wait to go ([waitsToGo]),
  /// and the server hasn't marked them given, as it does once a watch returns
  /// them or hc takes them typed in.
  bool queued(PageEntry entry) =>
      entry.yours &&
      !entry.givesNothing &&
      !waitsToGo(entry) &&
      entryNumberOf(entry.id) > watchedUpTo;

  /// Whether the server takes your edit or delete of your note or write
  /// numbered [number] on it (its `_waits`): it waits for Send notes, or no
  /// chat holds the page, and it never went.
  bool takesEdits(int number) => waitsToBeSent(
    number,
    together: notes == PageNotes.together || chat == null,
    sentUpTo: sentUpTo,
    watchedUpTo: watchedUpTo,
  );

  /// What a list of pages calls it: its title, else its topic as its bar
  /// says it.
  String get titleLabel => switch (title?.trim()) {
    final title? when title.isNotEmpty => title,
    _ => topicLabelOf(topic),
  };

  /// [titleLabel] as it's drawn: a review's as GitHub reads its PR's title,
  /// its code apart ([titleRunsOf]); a page's own as its file has it.
  List<LineRun> get titleRuns =>
      review ? titleRunsOf(titleLabel) : [LineRun(titleLabel)];

  /// It, held by [chat], or by no chat for none: a PR's review given by
  /// Ask an agent, or given back with Undo (S567; A392).
  AgentPage heldBy(ChatId? chat) => AgentPage(
    id: id,
    project: project,
    topic: topic,
    chat: chat,
    file: file,
    latestVersion: latestVersion,
    kind: kind,
    openedAt: openedAt,
    seenVersion: seenVersion,
    replyUnseen: replyUnseen,
    title: title,
    notes: notes,
    sentUpTo: sentUpTo,
    watchedUpTo: watchedUpTo,
    droppedAt: droppedAt,
    waitsOnYou: waitsOnYou,
    waitsOnYouSince: waitsOnYouSince,
    issue: issue,
    repository: repository,
    reviewRepository: reviewRepository,
    reviewPull: reviewPull,
    notesLine: notesLine,
  );

  AgentPage copyWith({
    ChatId? chat,
    int? latestVersion,
    int? seenVersion,
    bool? replyUnseen,
    String? title,
    PageNotes? notes,
    int? sentUpTo,
    int? watchedUpTo,
    ValueGetter<DateTime?>? droppedAt,
    ValueGetter<WorkWaits?>? waitsOnYou,
    ValueGetter<DateTime?>? waitsOnYouSince,
    String? notesLine,
  }) => AgentPage(
    id: id,
    project: project,
    topic: topic,
    chat: chat ?? this.chat,
    file: file,
    latestVersion: latestVersion ?? this.latestVersion,
    kind: kind,
    openedAt: openedAt,
    seenVersion: seenVersion ?? this.seenVersion,
    replyUnseen: replyUnseen ?? this.replyUnseen,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    sentUpTo: sentUpTo ?? this.sentUpTo,
    watchedUpTo: watchedUpTo ?? this.watchedUpTo,
    droppedAt: droppedAt == null ? this.droppedAt : droppedAt(),
    waitsOnYou: waitsOnYou == null ? this.waitsOnYou : waitsOnYou(),
    waitsOnYouSince: waitsOnYouSince == null
        ? this.waitsOnYouSince
        : waitsOnYouSince(),
    issue: issue,
    repository: repository,
    reviewRepository: reviewRepository,
    reviewPull: reviewPull,
    notesLine: notesLine ?? this.notesLine,
  );

  @override
  bool operator ==(Object other) =>
      other is AgentPage &&
      other.id == id &&
      other.project == project &&
      other.topic == topic &&
      other.chat == chat &&
      other.file == file &&
      other.latestVersion == latestVersion &&
      other.kind == kind &&
      other.openedAt == openedAt &&
      other.seenVersion == seenVersion &&
      other.replyUnseen == replyUnseen &&
      other.title == title &&
      other.notes == notes &&
      other.sentUpTo == sentUpTo &&
      other.watchedUpTo == watchedUpTo &&
      other.droppedAt == droppedAt &&
      other.waitsOnYou == waitsOnYou &&
      other.waitsOnYouSince == waitsOnYouSince &&
      other.issue == issue &&
      other.repository == repository &&
      other.reviewRepository == reviewRepository &&
      other.reviewPull == reviewPull &&
      other.notesLine == notesLine;

  @override
  int get hashCode => Object.hash(
    id,
    project,
    topic,
    chat,
    file,
    latestVersion,
    kind,
    openedAt,
    seenVersion,
    replyUnseen,
    title,
    notes,
    sentUpTo,
    watchedUpTo,
    droppedAt,
    waitsOnYou,
    Object.hash(
      waitsOnYouSince,
      issue,
      repository,
      reviewRepository,
      reviewPull,
      notesLine,
    ),
  );

  @override
  String toString() => 'AgentPage(${id.value}, $topic, v$latestVersion)';
}

/// What an entry of a page's thread is (pages.md, *S52's rule* 3 and 4).
enum PageEntryKind {
  /// Your note on an element of the page, which starts its thread.
  note,

  /// Your words in a note's thread, which open it again once resolved, as
  /// far as its agent wasn't given them yet.
  write,

  /// The agent's reply in a note's thread.
  reply,

  /// The agent's resolve of a note with no change.
  resolve,

  /// A version the agent published, which resolves the notes it answers.
  version,

  /// Your read of a note's replies, once the window showed its card whole
  /// (S63): the replies in its thread up to its `upTo` are no longer ones
  /// you haven't read.
  read,

  /// Your delete of a note or a write of yours while it waited to be sent
  /// (S81): it never reaches its agent, and a note's writes go with it. A
  /// view's thread keeps neither it nor what it deletes
  /// ([AgentPageView.gained]).
  delete,

  /// Your Send notes, or the switch to at once, that sent what waited
  /// (S81). A view's thread doesn't keep it: the page's row says how far
  /// your notes were sent ([AgentPage.sentUpTo]).
  send,

  /// Its agent's drop of the page (`ruddr page drop`, S83), with the open
  /// questions it withdrew ([PageEntry.opened]): its line in the chat says
  /// so.
  drop,

  /// Its agent's `ruddr page open` of the page it dropped (S83), which
  /// brings it back on its chat's pages: its line in the chat says so.
  back,

  /// An open of the page by another chat's agent, which moved it there
  /// (S114), from [PageEntry.fromChat] to [PageEntry.toChat]: its line in
  /// each says so, naming the other.
  move,

  /// A review's new head (S115), its [PageEntry.address] the commit and its
  /// [PageEntry.words] the subject: its line in the chat says so.
  commit,

  /// A unit's reviewer's finding on lines of its patch, in its team's
  /// review (S131): its file and lines in [PageEntry.path], the unit's name
  /// first, at its round's commit, [PageEntry.address]; its words, by its
  /// reviewer, [PageEntry.by], in its [PageEntry.round]. Its thread is the
  /// reviewer's, read-only to you, resolved once a later round's findings
  /// come or the unit passes.
  finding,

  /// Your edit of a note or a write of yours while it waits to be sent
  /// (S136): its words in place of the ones it had, which its agent gets as
  /// edited. A view's thread keeps the note or write as edited, not the
  /// edit ([AgentPageView.gained]).
  edit,

  /// A draft for GitHub in a PR's review's thread (S258; review.md, *Round
  /// 2*: "Draft comment asks the agent for your reply, which stands in the
  /// thread, Draft, yours to edit or discard"): its agent's, or your edit
  /// of it, [PageEntry.byYou]. The latest in a note's thread is its draft
  /// until a discard or a post takes it ([reviewDraftsOf]).
  draft,

  /// Your discard of a thread's draft (S258): it never reaches GitHub.
  discard,

  /// Post review sent a thread's draft (S258): its page on GitHub in
  /// [PageEntry.url], and the draft it sent in [PageEntry.sent].
  posted,

  /// Its agent's own note on a review's lines, or on the review itself
  /// (S333; `ruddr note open`), as yours are: its file and lines in
  /// [PageEntry.path] at the commit [PageEntry.address] names, those
  /// lines' text there in [PageEntry.text]; its Markdown in
  /// [PageEntry.words], and the chat whose agent wrote it in
  /// [PageEntry.byChat], whose face it keeps. It starts its own thread,
  /// which you answer and resolve as your note's, and it stays open until
  /// a resolve, its agent's or yours: never yours to edit or delete.
  agentNote,

  /// A review's close (S291; review.md, *A PR's review closes with its
  /// PR*): its PR merged or closed, as gh's read found it, its page on
  /// GitHub in [PageEntry.url], or its agent closed it (`ruddr review
  /// close`), with none; how in [PageEntry.words], `merged` or `closed`.
  /// Its line in the chat says so.
  close,

  /// Your opening again of a thread you had resolved (S1006), as you open
  /// GitHub's again there: its last resolve closes it no more, and its thread
  /// reads as before it.
  reopen,
}

/// One entry of a page's thread, in the order the server took it.
@immutable
class PageEntry {
  const PageEntry({
    required this.kind,
    required this.at,
    this.id,
    this.note,
    this.words,
    this.images = const [],
    this.chips = const [],
    this.version,
    this.path,
    this.text,
    this.address,
    this.quoted,
    this.answers = const [],
    this.opened = const [],
    this.upTo,
    this.deletes,
    this.edits,
    this.byYou = false,
    this.fromChat,
    this.toChat,
    this.by,
    this.round,
    this.byChat,
    this.asksDraft = false,
    this.github,
    this.url,
    this.sent,
    this.yourWord,
    this.sendId,
    this.editsTaken = const [],
    this.movedTo,
    this.goneAt,
  });

  final PageEntryKind kind;

  /// When the server took it.
  final DateTime at;

  /// A note's, a write's or a reply's own id on the page, as `n7`, numbered
  /// in the order they came; none for a resolve's, a version's or a read's.
  final String? id;

  /// The note it is on, by its number on the page, as `n3`; none for a
  /// version's.
  final String? note;

  /// Your words, in a note or a write, or the agent's reply, Markdown.
  final String? words;

  /// The images your note or write carried, kept with the page's chat's
  /// (S84): their ids, in order, the names the chat's images are served by.
  /// [words] holds `[image 1]` where each stood.
  final List<String> images;

  /// The skills and files you picked in your note's or write's [words]
  /// (S230; A175), where they stand in them, as you picked them: the
  /// page's agent gets each in its own form.
  final List<MessageChip> chips;

  /// The version a note was written on, or the one a version's entry made.
  final int? version;

  /// A note's element, by its path as the app's script writes it.
  final String? path;

  /// A note's element's text as it was, its first 300 characters.
  final String? text;

  /// The page's address as a note was written, with its state, as
  /// `#d-card`.
  final String? address;

  /// The words you selected in a note's element that it is on (S409;
  /// docs.md, *A note on words*): its card's head quotes them, and they
  /// stay marked while it's open; null for a note on the whole element.
  final QuotedWords? quoted;

  /// A version's: the notes it answers, which it resolves.
  final List<String> answers;

  /// A version's: the questions its agent opened since the version before,
  /// by their codes, as `p9`; a drop's, the open questions it withdrew.
  final List<String> opened;

  /// A resolve's or a version's: the number of the latest of your notes and
  /// writes its agent had been given then, as 7 for `n7`. It closes a note
  /// only up to that: your words after it leave the note open. A read's:
  /// the latest reply in its note's thread it reads, as 5 for `n5`.
  final int? upTo;

  /// A delete's: the note or write it deletes, as `n3`.
  final String? deletes;

  /// An edit's: the note or write it edits, as `n3` (S136).
  final String? edits;

  /// A resolve's: whether you made it, from its card's head (L117), which
  /// closes every word of yours in its thread; else its agent's
  /// `ruddr note resolve`.
  final bool byYou;

  /// A move's (S114): the chat it left, whose line says to which chat it
  /// went.
  final ChatId? fromChat;

  /// A move's (S114): the chat it came to, whose line, by the page's card,
  /// says from which chat it came.
  final ChatId? toChat;

  /// A finding's (S131): the unit's reviewer who gave it, as
  /// `app-reviewer`, and the unit's round it was given in.
  final String? by;
  final int? round;

  /// Its agent's own note's (S333): the chat whose agent wrote it, whose
  /// face it keeps wherever the page goes after.
  final ChatId? byChat;

  /// Whether your note or write in a PR's review is Draft comment (S258),
  /// asking its agent for your words for GitHub.
  final bool asksDraft;

  /// A PR's review's note in a thread of GitHub's (S258): that thread, by
  /// its first comment's id. A post's: what GitHub made of its draft.
  final int? github;

  /// A post's (S258): the page on GitHub of what it sent.
  final String? url;

  /// A post's (S258): the draft it sent, as `n9`, so that a draft written
  /// while it went stays its thread's draft.
  final String? sent;

  /// Whose word a draft is in its note's thread, where its writer doesn't
  /// say it (A717), true for yours: one you made of its agent's reply, Make
  /// it the draft (S304), whose agent stays its author; or one your Undo put
  /// back (S709), as its thread stood before you discarded it. None for its
  /// writer's, as any other entry is ([byYou]).
  final bool? yourWord;

  /// Your note's or write's send id, the app's id for it, which the server
  /// takes once (S491): it takes the place of the one on its way with that
  /// id (A338); none for one sent without, or anything else.
  final String? sendId;

  /// The send ids of your edits it took (S497; A347), in the order they
  /// came, its words, images and chips the last's: where an edit on its way
  /// sees it taken, as the edit itself isn't kept (S136). None for one
  /// never edited, or edited without an id.
  final List<String> editsTaken;

  /// Whether what you sent with [sendId] made it: it, or an edit it took.
  bool madeBy(String sendId) =>
      this.sendId == sendId || editsTaken.contains(sendId);

  /// A note's on an issue's words (S591): where they start now in their
  /// post's or comment's Markdown, which the server found again after an
  /// edit on GitHub; null where they stand as written, or are gone.
  final int? movedTo;

  /// A note's on an issue's words (S591): when the server found them, or
  /// the comment they were in, gone from GitHub. The thread stays, and
  /// says so. Null while they're there.
  final DateTime? goneAt;

  /// Whether it is your words, a note or a write: typed into the agent,
  /// as a message of yours is.
  bool get yours => kind == PageEntryKind.note || kind == PageEntryKind.write;

  /// Whether it's a new word of its agent's in a note's thread, which you
  /// read there, as the server has it (its `_agentSaid`): a reply, its own
  /// note (S333), or a draft for GitHub it wrote (S258), never one of yours,
  /// nor one you made of its reply or your Undo put back ([yourWord]).
  bool get agentSaid => switch (kind) {
    PageEntryKind.reply || PageEntryKind.agentNote => true,
    PageEntryKind.draft => !byYou && yourWord == null,
    _ => false,
  };

  /// Whether it's a note or a write of yours that holds nothing for its agent,
  /// no words, no picture and no draft asked, as the note Resolve begins in a
  /// thread of GitHub's that holds none of yours (S304): it's never sent, as
  /// the server has it (its `_givesNothing`). A page's card, sent without its
  /// notes' words (S527), tells such a one's [words] blank, so one whose words
  /// aren't told is taken to hold some.
  bool get givesNothing =>
      yours && (words?.trim().isEmpty ?? false) && images.isEmpty && !asksDraft;

  /// It with [words], [images] and [chips] in place of its own, as an edit
  /// leaves a note or a write (S136; S230), with [editSendId], the edit's
  /// send id, among those it took ([editsTaken]).
  PageEntry edited(
    String? words,
    List<String> images, [
    List<MessageChip> chips = const [],
    String? editSendId,
  ]) => _with(
    words: words,
    images: images,
    chips: chips,
    editsTaken: List.unmodifiable([...editsTaken, ?editSendId]),
    movedTo: movedTo,
    goneAt: goneAt,
  );

  /// A post's of yours (S258), told again, as [told]: what GitHub made of it,
  /// and whether it's there still, in its own place, when it went (A724).
  PageEntry postedAs(PageEntry told) => PageEntry(
    kind: told.kind,
    at: at,
    note: told.note,
    words: told.words,
    github: told.github,
    url: told.url,
    sent: told.sent,
    goneAt: told.goneAt,
  );

  /// It where [told], the same note told again as an edit on GitHub moved
  /// its words or took them out (S591), has them: its own words stay as it
  /// holds them, your edit of them included, which that note, as you first
  /// wrote it, doesn't have.
  PageEntry standingAs(PageEntry told) => _with(
    words: words,
    images: images,
    chips: chips,
    editsTaken: editsTaken,
    movedTo: told.movedTo,
    goneAt: told.goneAt,
  );

  PageEntry _with({
    required String? words,
    required List<String> images,
    required List<MessageChip> chips,
    required List<String> editsTaken,
    required int? movedTo,
    required DateTime? goneAt,
  }) => PageEntry(
    kind: kind,
    at: at,
    id: id,
    note: note,
    words: words,
    images: images,
    chips: chips,
    version: version,
    path: path,
    text: text,
    address: address,
    quoted: quoted,
    answers: answers,
    opened: opened,
    upTo: upTo,
    deletes: deletes,
    edits: edits,
    byYou: byYou,
    fromChat: fromChat,
    toChat: toChat,
    by: by,
    round: round,
    byChat: byChat,
    asksDraft: asksDraft,
    github: github,
    url: url,
    sent: sent,
    yourWord: yourWord,
    sendId: sendId,
    editsTaken: editsTaken,
    movedTo: movedTo,
    goneAt: goneAt,
  );

  @override
  bool operator ==(Object other) =>
      other is PageEntry &&
      other.kind == kind &&
      other.at == at &&
      other.id == id &&
      other.note == note &&
      other.words == words &&
      listEquals(other.images, images) &&
      listEquals(other.chips, chips) &&
      other.version == version &&
      other.path == path &&
      other.text == text &&
      other.address == address &&
      other.quoted == quoted &&
      listEquals(other.answers, answers) &&
      listEquals(other.opened, opened) &&
      other.upTo == upTo &&
      other.deletes == deletes &&
      other.edits == edits &&
      other.byYou == byYou &&
      other.fromChat == fromChat &&
      other.toChat == toChat &&
      other.by == by &&
      other.round == round &&
      other.byChat == byChat &&
      other.asksDraft == asksDraft &&
      other.github == github &&
      other.url == url &&
      other.sent == sent &&
      other.yourWord == yourWord &&
      other.sendId == sendId &&
      listEquals(other.editsTaken, editsTaken) &&
      other.movedTo == movedTo &&
      other.goneAt == goneAt;

  @override
  int get hashCode => Object.hash(
    kind,
    at,
    id,
    note,
    words,
    Object.hash(Object.hashAll(images), Object.hashAll(chips)),
    version,
    path,
    text,
    Object.hash(address, quoted),
    Object.hashAll(answers),
    Object.hashAll(opened),
    upTo,
    deletes,
    edits,
    byYou,
    fromChat,
    toChat,
    Object.hash(by, round, byChat, asksDraft, github, url, sent, sendId),
    Object.hash(Object.hashAll(editsTaken), movedTo, goneAt, yourWord),
  );

  @override
  String toString() => 'PageEntry(${kind.name}, ${id ?? note ?? 'v$version'})';
}

/// A page's version as its panel shows it (pages.md, *S52's rule* 7): the
/// file it opens with, what it names that wasn't there, the page's thread
/// as it is now, and its notes with a reply you haven't read.
@immutable
class AgentPageView {
  const AgentPageView({
    required this.page,
    required this.version,
    required this.file,
    this.missing = const [],
    this.thread = const [],
    this.unread = const {},
    this.opened = const {},
  });

  final PageId page;
  final int version;

  /// The file the version opens with, by its path in the version, which is
  /// its path from the chat's folder.
  final String file;

  /// The files the page names by a relative address that weren't there as
  /// the version was made.
  final List<String> missing;

  /// The page's thread, oldest first.
  final List<PageEntry> thread;

  /// The notes with a reply in their thread you haven't read, by their
  /// numbers, as the server marks them for every device (S63).
  final Set<String> unread;

  /// The notes your words on their way in them open again, by their
  /// numbers, as the server will once it takes them (threads.md: "Writing
  /// opens it again"; A425): never the server's, only your acts' on it.
  final Set<String> opened;

  /// The page's notes, as [pageNotesOf] reads them from its thread, each
  /// marked while it has a reply you haven't read: read once for each view,
  /// whoever asks, as a review's thousands of threads are read on every
  /// pick otherwise (A306).
  List<PageNote> get notes =>
      _notes[this] ??= pageNotesOf(thread, unread: unread, opened: opened);
  static final _notes = Expando<List<PageNote>>('notes');

  /// The number of its thread's latest entry, as [lastNumberOf] reads it: what
  /// a read of the page says it had drawn (S830).
  int get lastEntry => lastNumberOf(thread.map((entry) => entry.id));

  /// It with [entry], the next of its thread, as the server streams it: a
  /// reply, or a draft for GitHub its agent wrote (S258), marks its note as
  /// one with a reply you haven't read, as its agent's own note marks itself
  /// (S333; [PageEntry.agentSaid]), and a read of yours that reaches
  /// the note's latest reply clears the mark, as your write in the note's
  /// thread and your resolve of it do, read as far as its agent's words
  /// before them (L338). Your
  /// delete takes the note or write it deletes out of the thread, a note's
  /// writes with it, and is kept no more than a send is (S81). Your edit
  /// puts its words and images in the note's or the write's place, and
  /// isn't kept either (S136). A note told again, as one whose words an edit
  /// on GitHub moved or took out (S591), stands as it does, where they are
  /// now ([PageEntry.standingAs]); and so does a post of a draft, once GitHub
  /// names the comment it made ([PageEntry.postedAs]; A724).
  AgentPageView gained(PageEntry entry) {
    final unread = {...this.unread};
    var thread = [...this.thread];
    switch (entry) {
      case PageEntry(
        kind: PageEntryKind.reply || PageEntryKind.draft,
        agentSaid: true,
        :final note?,
      ):
        unread.add(note);
        thread.add(entry);
      case PageEntry(kind: PageEntryKind.agentNote, :final id?):
        unread.add(id);
        thread.add(entry);
      case PageEntry(kind: PageEntryKind.read, :final note?)
          when (entry.upTo ?? 0) >= _latestReplyIn(note):
        unread.remove(note);
        thread.add(entry);
      case PageEntry(kind: PageEntryKind.write, :final note?) ||
          PageEntry(kind: PageEntryKind.resolve, byYou: true, :final note?):
        unread.remove(note);
        thread.add(entry);
      case PageEntry(kind: PageEntryKind.delete, :final deletes?):
        thread = [
          for (final each in thread)
            if (each.id != deletes &&
                !(each.kind == PageEntryKind.write && each.note == deletes))
              each,
        ];
        unread.remove(deletes);
      case PageEntry(kind: PageEntryKind.edit, :final edits?):
        thread = [
          for (final each in thread)
            each.id == edits && each.yours
                ? each.edited(
                    entry.words,
                    entry.images,
                    entry.chips,
                    entry.sendId,
                  )
                : each,
        ];
      case PageEntry(
        kind: PageEntryKind.delete || PageEntryKind.send || PageEntryKind.edit,
      ):
        break;
      case PageEntry(kind: PageEntryKind.note, :final id?)
          when thread.any((each) => each.id == id):
        thread = [
          for (final each in thread)
            each.id == id ? each.standingAs(entry) : each,
        ];
      case PageEntry(kind: PageEntryKind.posted, :final sent?)
          when thread.any(
            (each) => each.kind == PageEntryKind.posted && each.sent == sent,
          ):
        thread = [
          for (final each in thread)
            each.kind == PageEntryKind.posted && each.sent == sent
                ? each.postedAs(entry)
                : each,
        ];
      default:
        thread.add(entry);
    }
    return AgentPageView(
      page: page,
      version: version,
      file: file,
      missing: missing,
      thread: List.unmodifiable(thread),
      unread: Set.unmodifiable(unread),
      opened: opened,
    );
  }

  /// It with [note] open again, as your words on their way in it make it
  /// ([opened]).
  AgentPageView openedAgain(String note) => AgentPageView(
    page: page,
    version: version,
    file: file,
    missing: missing,
    thread: thread,
    unread: unread,
    opened: Set.unmodifiable({...opened, note}),
  );

  /// It with each of [entries] after its thread, in their order, as
  /// [gained] takes each.
  AgentPageView gainedAll(Iterable<PageEntry> entries) =>
      entries.fold(this, (view, entry) => view.gained(entry));

  /// Your notes and writes in its thread that wait to go on [page], its row
  /// ([AgentPage.waitsToGo]), in the order you wrote them (S81).
  List<PageEntry> waitingOn(AgentPage page) => [
    for (final entry in thread)
      if (page.waitsToGo(entry)) entry,
  ];

  /// Your notes and writes on it that no agent was given yet, as [page]'s row
  /// has it: those a give takes with its ask, waiting or not (S567, S591), but
  /// for one that gives it nothing ([PageEntry.givesNothing]).
  List<PageEntry> notGivenOn(AgentPage page) => [
    for (final entry in thread)
      if (entry.yours &&
          !entry.givesNothing &&
          entryNumberOf(entry.id) > page.watchedUpTo)
        entry,
  ];

  /// The number of the latest reply in [note]'s thread, its agent's draft
  /// for GitHub (S258) and its own note that starts it (S333) ones too, as 5
  /// for `n5`; 0 for none.
  int _latestReplyIn(String note) => thread.fold(
    0,
    (latest, entry) => entry.agentSaid && (entry.note ?? entry.id) == note
        ? math.max(latest, entryNumberOf(entry.id))
        : latest,
  );

  @override
  bool operator ==(Object other) =>
      other is AgentPageView &&
      other.page == page &&
      other.version == version &&
      other.file == file &&
      listEquals(other.missing, missing) &&
      listEquals(other.thread, thread) &&
      setEquals(other.unread, unread) &&
      setEquals(other.opened, opened);

  @override
  int get hashCode => Object.hash(
    page,
    version,
    file,
    Object.hashAll(missing),
    Object.hashAll(thread),
    Object.hashAllUnordered(unread),
    Object.hashAllUnordered(opened),
  );
}

/// A note on a page (the decisions page's *Its thread*): the element it
/// pins, its words, and its thread, which a version answering it resolves,
/// as a resolve does, and your words in it open again; and whether a reply
/// in it is one you haven't read.
@immutable
class PageNote {
  const PageNote({
    required this.id,
    required this.first,
    required this.thread,
    required this.standing,
    this.said,
    this.agentsLast = false,
    this.resolvedIn,
    this.unread = false,
    this.readUpTo = 0,
  });

  /// Its number on the page, as `n3`.
  final String id;

  /// The note that starts it.
  final PageEntry first;

  /// Its thread: the note, then each write, reply, resolve and version
  /// that names it, and a PR's review's drafts for GitHub (S258), in order.
  final List<PageEntry> thread;

  /// Where it stands in its list's three groups, as its thread reads
  /// ([ThreadStanding]).
  final Standing standing;

  /// The last thing said in it, by which it stands ([ThreadStanding]): your
  /// words or its agent's, its draft for GitHub (S258) and what you did with
  /// it among them (A717); none for a finding's thread nobody wrote in.
  final PageEntry? said;

  /// Whether that's its agent's.
  final bool agentsLast;

  /// What resolved it last, while it stays resolved: the version that
  /// answers it, or 0 for a resolve with no change. Null while it is open.
  final int? resolvedIn;

  /// Whether a reply in its thread is one you haven't read, as the server
  /// marks it.
  final bool unread;

  /// The number of the latest reply in its thread your reads reached, as 5
  /// for `n5`; 0 for none.
  final int readUpTo;

  bool get open => resolvedIn == null;

  /// Whether it is a unit's reviewer's finding (S131), not a note of
  /// yours: its thread is the reviewer's, read-only to you.
  bool get finding => first.kind == PageEntryKind.finding;

  /// Whether it is its agent's own note (S333), not yours: you answer it
  /// and resolve it as yours, but it is never yours to edit or delete.
  bool get agents => first.kind == PageEntryKind.agentNote;

  /// Its last word, which stands it wherever it shows (A205's ruling): the
  /// latest of your words, sent or waiting to go, its agent's replies and
  /// its agent's own note (S333); none for a thread with none, as one begun
  /// with no words for its agent ([PageEntry.givesNothing]).
  PageEntry? get lastWord => thread
      .where(
        (entry) =>
            entry.yours && !entry.givesNothing ||
            entry.kind == PageEntryKind.reply ||
            entry.kind == PageEntryKind.agentNote,
      )
      .lastOrNull;

  /// The ids of the replies a mark for one you haven't read is on, while
  /// it is [unread]: those of [repliesSinceYours] after the latest your
  /// reads reached.
  List<String> get unreadReplies => !unread
      ? const []
      : [
          for (final reply in repliesSinceYours)
            if (entryNumberOf(reply) > readUpTo) reply,
        ];

  /// The ids of the replies after your last words in it, which alone can
  /// be new to you: its agent's own note that starts it among them (S333),
  /// and the draft for GitHub that stands in it, when its agent wrote it,
  /// never your edit of one, which the server counts as its words you
  /// haven't read too (S258). A draft it replaced, discarded or posted
  /// stands nowhere to be read ([reviewDraftsOf]).
  List<String> get repliesSinceYours {
    final draft = reviewDraftsOf(thread)[id];
    final last = thread.lastIndexWhere((entry) => entry.yours);
    return [
      for (final entry in thread.skip(last + 1))
        if (entry.agentSaid &&
            (entry.kind != PageEntryKind.draft || identical(entry, draft)))
          ?entry.id,
    ];
  }

  /// Its element, by its path as the app's script writes it.
  String get path => first.path ?? '';

  /// Its element's text as it was.
  String get text => first.text ?? '';

  /// The page's address as it was written, with its state.
  String get address => first.address ?? '';

  /// The words in its element it is on, its card's head quoting them;
  /// null for one on the whole element.
  QuotedWords? get quoted => first.quoted;

  /// Its words as the note has them: yours, or its agent's in its own
  /// (S333).
  String get words => first.words ?? '';

  /// What a line that stands for it says: its [words], or with none that
  /// it's a picture, or how many (L684); for one with neither, the comment of
  /// yours that Post review sent from it (A724).
  String get lineText => words.trim().isEmpty && first.images.isEmpty
      ? lineWordsOf(postedWords, 0)
      : lineWordsOf(words, first.images.length);

  /// The words of the comment Post review sent from it first (S258);
  /// empty for none.
  String get postedWords {
    for (final entry in thread) {
      if (entry.kind == PageEntryKind.posted) {
        return postedWordsOf(entry, thread) ?? '';
      }
    }
    return '';
  }

  @override
  bool operator ==(Object other) =>
      other is PageNote &&
      other.id == id &&
      other.first == first &&
      listEquals(other.thread, thread) &&
      other.resolvedIn == resolvedIn &&
      other.unread == unread &&
      other.readUpTo == readUpTo;

  @override
  int get hashCode => Object.hash(
    id,
    first,
    Object.hashAll(thread),
    resolvedIn,
    unread,
    readUpTo,
  );
}

/// The words of [posted], a post of a draft of yours in [thread] (S258): the
/// draft's that went, or its own where you wrote it again as it went, as your
/// summary on Post's sheet; none for a draft [thread] doesn't hold.
String? postedWordsOf(PageEntry posted, Iterable<PageEntry> thread) =>
    posted.words ??
    thread
        .where(
          (entry) =>
              entry.kind == PageEntryKind.draft &&
              entry.id != null &&
              entry.id == posted.sent,
        )
        .firstOrNull
        ?.words;

/// The notes [thread] holds, in the order they were written, each with its
/// own thread: a version's entry joins each note it answers, and a resolve
/// its note. Each closes its note up to its `upTo`, the latest of your
/// notes and writes its agent had been given, so a note stays open while
/// words of yours in it, its note or a write, came after the last it was
/// closed up to ([ThreadStanding]; pages.md, *S52's rule* 3 and 4), and
/// stands by whose the last word in it is, a draft for GitHub's too. Your
/// reads join no thread: each keeps how far its note's replies were read.
/// Those [unread] names are marked as having a reply you haven't read, and
/// those [opened] names stand open, your words on their way in them.
List<PageNote> pageNotesOf(
  List<PageEntry> thread, {
  Set<String> unread = const {},
  Set<String> opened = const {},
}) {
  final firsts = <String, PageEntry>{};
  final threads = <String, List<PageEntry>>{};
  // Per note: where its thread stands, the last thing said in it, what closed
  // it last: a version, or 0 for a resolve; and how far your reads reached.
  final stands = <String, ThreadStanding>{};
  final said = <String, PageEntry>{};
  final closedBy = <String, int>{};
  final readUpTo = <String, int>{};
  void close(String id, PageEntry entry, int by) {
    threads[id]!.add(entry);
    closedBy[id] = by;
    stands[id]!.closed(entry.upTo ?? 0);
  }

  for (final entry in thread) {
    switch (entry.kind) {
      // A unit's reviewer's finding (S131) starts its thread as your note
      // does, and its reviewer's resolve closes it; so does its agent's
      // own note (S333), which a resolve, its agent's or yours, closes.
      case PageEntryKind.note ||
          PageEntryKind.finding ||
          PageEntryKind.agentNote:
        final id = entry.note ?? entry.id;
        if (id == null || firsts.containsKey(id)) continue;
        firsts[id] = entry;
        threads[id] = [entry];
        stands[id] = ThreadStanding(
          entryNumberOf(entry.id ?? id),
          agents: entry.kind == PageEntryKind.agentNote,
        );
        if (entry.kind != PageEntryKind.finding && !entry.givesNothing) {
          said[id] = entry;
        }
      case PageEntryKind.version:
        for (final id in entry.answers) {
          if (!firsts.containsKey(id)) continue;
          close(id, entry, entry.version ?? 0);
        }
      // Your resolve reads its note as far as its agent's words before it,
      // its replies or its own note (L338), as the server counts it.
      case PageEntryKind.resolve:
        final id = entry.note;
        if (id == null || !firsts.containsKey(id)) continue;
        if (entry.byYou) {
          for (final each in threads[id]!) {
            if (!each.agentSaid) continue;
            readUpTo[id] = math.max(readUpTo[id] ?? 0, entryNumberOf(each.id));
          }
        }
        close(id, entry, 0);
      case PageEntryKind.reopen:
        final id = entry.note;
        if (id == null || !firsts.containsKey(id)) continue;
        final entries = threads[id]!;
        final resolve = entries.lastIndexWhere(
          (each) => each.kind == PageEntryKind.resolve,
        );
        if (resolve >= 0) entries.removeAt(resolve);
        closedBy.remove(id);
        stands[id]!.openedAgain();
      // A PR's review's drafts for GitHub (S258) join their note's thread,
      // as its replies do, each a word of whoever wrote it, and what you do
      // with one yours (A717): none closes or opens it.
      case PageEntryKind.write ||
          PageEntryKind.reply ||
          PageEntryKind.draft ||
          PageEntryKind.discard ||
          PageEntryKind.posted:
        final id = entry.note;
        if (id == null || !firsts.containsKey(id)) continue;
        threads[id]!.add(entry);
        final stand = stands[id]!;
        final number = entryNumberOf(entry.id);
        var last = true;
        switch (entry.kind) {
          case PageEntryKind.write:
            stand.wrote(number);
          case PageEntryKind.draft:
            stand.drafted(number, byYou: entry.yourWord ?? entry.byYou);
          case PageEntryKind.discard:
            stand.discarded();
          case PageEntryKind.posted:
            last = stand.posted(switch (entry.sent) {
              final sent? => entryNumberOf(sent),
              null => null,
            });
          default:
            stand.replied();
        }
        if (last && !entry.givesNothing) said[id] = entry;
      case PageEntryKind.read:
        final id = entry.note;
        if (id == null || !firsts.containsKey(id)) continue;
        readUpTo[id] = math.max(readUpTo[id] ?? 0, entry.upTo ?? 0);
      // A view's thread keeps none of these ([AgentPageView.gained]), and
      // a drop, a coming back, a move, a review's commit or its close is
      // the page's, no note's.
      case PageEntryKind.delete ||
          PageEntryKind.send ||
          PageEntryKind.edit ||
          PageEntryKind.drop ||
          PageEntryKind.back ||
          PageEntryKind.move ||
          PageEntryKind.commit ||
          PageEntryKind.close:
        continue;
    }
  }
  for (final id in opened) {
    stands[id]?.openedAgain();
  }
  return [
    for (final MapEntry(key: id, value: first) in firsts.entries)
      PageNote(
        id: id,
        first: first,
        thread: List.unmodifiable(threads[id]!),
        standing: stands[id]!.standing,
        said: said[id],
        agentsLast: stands[id]!.agentsLast,
        resolvedIn: stands[id]!.open ? null : closedBy[id],
        unread: unread.contains(id),
        readUpTo: readUpTo[id] ?? 0,
      ),
  ];
}

/// The number of a note's, a write's or a reply's [id] on its page, as 7
/// for `n7`; 0 for none.
int entryNumberOf(String? id) =>
    int.tryParse(RegExp(r'^n(\d+)$').firstMatch(id ?? '')?.group(1) ?? '') ?? 0;

/// The number of the latest of a thread's entries, by their [ids], each as
/// [entryNumberOf] reads it: what a read says it had drawn (S830). 0 for
/// none.
int lastNumberOf(Iterable<String?> ids) =>
    ids.fold(0, (last, id) => math.max(last, entryNumberOf(id)));

/// The tag of the element [path] ends on, as the app's script writes paths:
/// `#desktop > div:nth-child(3) > button:nth-child(2)` ends on a button.
String tagOfPath(String path) {
  final last = path.split('>').last.trim();
  final end = last.indexOf(':');
  final tag = end < 0 ? last : last.substring(0, end);
  return tag.startsWith('#') ? '' : tag;
}

/// What an element is called, as a note or a question on it says it: its
/// [text], on one line, or its [tag] while it has none.
String elementNameOf(String text, String tag) {
  final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return line.isNotEmpty ? line : tag;
}
