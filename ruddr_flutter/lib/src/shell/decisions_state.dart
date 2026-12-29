import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/quoted_words.dart';
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import '../widgets/held_here.dart';
import 'chat_models.dart' show chatModelsProvider, liveChatModelsProvider;
import 'box_lists.dart' show givenPicksProvider;
import 'composer.dart' show composerDraftsProvider, composerNotSentProvider;
import 'composer_images.dart' show composerImagesProvider;
import 'new_chat.dart';
import 'open_chat.dart';
import 'pages_elsewhere.dart'
    show PagesElsewhere, openPageElsewhere, pagesThereProvider;
import 'pages_state.dart';
import 'phone_line.dart';
import 'project_decisions.dart' show chatDecisionsProvider;
import '../model/files.dart' show FilesLines;
import '../model/thread.dart' show YourImage;
import 'draft_sync.dart';
import 'files_state.dart' show filesPlaceProvider, FilesOf, FilesPlace;
import 'kept_boxes.dart';
import 'kept_follow.dart';
import 'list_spots.dart' show ListFolds, listSpotsProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'project_work.dart' show CodeShows, codeShowsProvider;
import 'rail_state.dart';
import 'review_state.dart' show reviewCardProvider, ReviewThreadCard;
import 'routines_state.dart' show chatRoutinesProvider;
import 'sent_once.dart';
import 'trail.dart';

// What the window keeps of the decisions (decisions.md): each one's view,
// read as its panel or its row needs it, the side panel that shows one, and
// what its capture bar shows.

/// What each decision's own read last told, its latest version with its
/// options' bodies, its commits and its thread, by its id, kept in memory
/// for the window's life: a decision you opened before opens on it at
/// once, and its read's snapshot brings what changed (loading.md, *What it
/// read rises in as the face goes*). Nothing goes to the device's disk.
final decisionViewsKeptProvider = Provider<Map<DecisionId, DecisionView>>(
  (_) => {},
);

/// Decision [id] as its panel shows it, as its own read has it
/// ([DecisionViewFollow]), failed too: on its way till it first comes, and
/// as it last told from its first frame once it came before.
final decisionViewProvider = NotifierProvider.autoDispose
    .family<DecisionViewFollow, AsyncValue<DecisionView>, DecisionId>(
      DecisionViewFollow.new,
    );

/// Follows decision [key]'s own read from what it last told
/// ([decisionViewsKeptProvider]), as a project's artifacts are followed
/// ([KeptFollow]): read again when its row tells of a new version, which
/// comes only on a new watch (decisions.get), the last one standing till
/// it comes. A decision the server refuses fails it, while it has told
/// none.
class DecisionViewFollow extends KeptFollow<DecisionId, DecisionView> {
  DecisionViewFollow(super.key);

  @override
  Map<DecisionId, DecisionView> get kept => ref.read(decisionViewsKeptProvider);

  /// What the server tells of it, as your acts on it on their way make it
  /// ([decisionViewActs]; A519): a note that waits leaves its thread in the
  /// frame you delete it.
  @override
  Stream<DecisionView> follow() {
    ref.watch(
      decisionsProvider.select(
        (decisions) => decisions.value
            ?.where((decision) => decision.id == key)
            .firstOrNull
            ?.latestVersion,
      ),
    );
    return heldWithActs(
      ref,
      decisionViewActs,
      ref.watch(backendProvider).watchDecision(key),
      (view) => [(id: key, view: view)],
      (held) => held.id,
      withList: (_, made, {required heard}) => made.single.view,
    );
  }
}

/// The entry your words sent with [sendId] made, as decision [id]'s view
/// holds it, as its panel shows it ([decisionViewProvider]), which takes
/// their place where they stood on their way (A338): the one carrying
/// [sendId] (S491), or the note an edit sent with it went into (A347), or,
/// once the server answered it [made], the one with its id, as a server
/// before S491 carries no send's id; null until it holds it. An edit
/// answered with no send's id, by a server before S497, is [made] itself,
/// as [pageEntrySent]'s is.
ProviderListenable<DecisionEntry?> decisionEntrySent(
  DecisionId id,
  String sendId, {
  DecisionEntry? made,
}) => decisionViewProvider(id).select(
  (view) => switch (made) {
    DecisionEntry(kind: DecisionEntryKind.edit, sendId: null) => made,
    _ =>
      view.value?.thread
          .where(
            (entry) =>
                entry.sendId == sendId ||
                entry.editsTaken.contains(sendId) ||
                (made?.id != null && entry.id == made?.id),
          )
          .firstOrNull,
  },
);

/// An open decision as Needs you or Not blocking lists it, with its
/// question.
@immutable
class ListedDecision {
  const ListedDecision(this.decision, this.question);

  final Decision decision;

  /// Its question, from its latest version.
  final String question;

  @override
  bool operator ==(Object other) =>
      other is ListedDecision &&
      other.decision == decision &&
      other.question == question;

  @override
  int get hashCode => Object.hash(decision, question);
}

/// Each open decision, in the order they were opened, with its question as
/// its row says it (S527; chat-open/p2 A), so that its row comes whole
/// with the list (decisions-app.md, A36's answer 1), and no decision's own
/// read is opened for it: its topic and code for a row that says none.
final listedDecisionsProvider = Provider<List<ListedDecision>>((ref) {
  final decisions = ref.watch(decisionsProvider).value ?? const <Decision>[];
  return [
    for (final decision in decisions)
      if (decision.open)
        ListedDecision(
          decision,
          decision.question.isEmpty ? decision.name : decision.question,
        ),
  ];
});

/// Version [version] of decision [id], as its history and Show read it: its
/// blocks then (decisions.get with a version). Its captures aren't the
/// version's, since a capture replaces its name (decisions-app.md, A38's
/// answers), so nothing shows them. A version the server refuses fails it.
final decisionVersionProvider = StreamProvider.autoDispose
    .family<DecisionView, (DecisionId, int)>(
      (ref, key) =>
          ref.watch(backendProvider).watchDecision(key.$1, version: key.$2),
      retry: (_, _) => null,
    );

/// What the side panel shows of its decision (the decisions page's history
/// state): the decision, its history, or one of its versions, which Show
/// opens from the history, read-only.
enum PanelPage { decision, history, version }

/// What the side panel holds, each kind behind its door in the chat's
/// header (navigation.md, *One door per kind*): Pages, a chat's pages, a
/// page its agent draws or a web page by its address; Decisions, a
/// chat's decisions or one of them; Threads, a chat's own threads
/// (design page 11; threads.md); and Code, a chat's work and its
/// worktree's files, and a review of it, which is never a page (A156;
/// review.md, *Round 4*, Where a review opens).
enum PanelKind {
  pages('Pages'),
  decisions('Decisions'),
  threads('Threads'),
  code('Code'),

  /// A chat's terminals of yours, its team's (S378; terminal.md, *A chat's
  /// own terminals*): its door stands last, before ⋯.
  terminals('Terminals'),

  /// What a chat's agent does by itself (S682; routines.md, *In its chat*):
  /// its door, the clock, stands after the others.
  routines('Routines');

  const PanelKind(this.label);

  /// Its name, as its door and the panel's head say it.
  final String label;
}

/// What a page's column shows beside it (the decisions page's *A page in the
/// app*): its open questions and notes, a note's thread, or a question.
@immutable
sealed class PageShows {
  const PageShows();
}

/// What a chat's Threads shows (threads.md, *The panel is a page's
/// margin*): its threads as a page's margin, one of them whole in its
/// card or given the whole panel, or a new one from a message of the
/// chat, Reply in thread's.
@immutable
sealed class ThreadShows {
  const ThreadShows();
}

/// The chat's threads, each card as its group has it.
final class ThreadList extends ThreadShows {
  const ThreadList();

  @override
  bool operator ==(Object other) => other is ThreadList;

  @override
  int get hashCode => (ThreadList).hashCode;
}

/// [thread] whole in its card, ringed, where it stands among the others;
/// or, [panel], given the whole panel (Open in the panel).
final class ThreadFocus extends ThreadShows {
  const ThreadFocus(this.thread, {this.panel = false});

  final ChatThreadId thread;
  final bool panel;

  @override
  bool operator ==(Object other) =>
      other is ThreadFocus && other.thread == thread && other.panel == panel;

  @override
  int get hashCode => Object.hash(thread, panel);
}

/// A new thread from the chat's message [from], by its id, its card on
/// top of the others: Reply in thread's (threads.md), or Start a thread's
/// on the [words] you selected in it (docs.md, *A note on words*).
final class ThreadReply extends ThreadShows {
  const ThreadReply(this.from, {this.words});

  final String from;
  final QuotedWords? words;

  @override
  bool operator ==(Object other) =>
      other is ThreadReply && other.from == from && other.words == words;

  @override
  int get hashCode => Object.hash(ThreadReply, from, words);
}

/// The page's open questions in page order, then its notes.
final class PageList extends PageShows {
  const PageList();

  @override
  bool operator ==(Object other) => other is PageList;

  @override
  int get hashCode => (PageList).hashCode;
}

/// One of the page's notes, by its number, as `n3`, with its thread.
final class PageNoteShows extends PageShows {
  const PageNoteShows(this.note);

  final String note;

  @override
  bool operator ==(Object other) =>
      other is PageNoteShows && other.note == note;

  @override
  int get hashCode => note.hashCode;
}

/// One of the page's questions, answered beside the drawing.
final class PageQuestionShows extends PageShows {
  const PageQuestionShows(this.question);

  final DecisionId question;

  @override
  bool operator ==(Object other) =>
      other is PageQuestionShows && other.question == question;

  @override
  int get hashCode => question.hashCode;
}

/// One opening of [chat]'s review (A132): the request its place in the
/// side panel belongs to while the server answers it, known by its
/// identity, so that an answer lands only for the opening that is still
/// its panel's ([SidePanels._reviews]).
final class ReviewAsked {
  ReviewAsked(this.chat);

  /// The chat whose review it is; none for a PR's, which a row opens with
  /// no chat (S567).
  final ChatId? chat;
}

/// What Code holds in a side panel (A156; review.md, *Round 4*, Where a
/// review opens): the chat whose code its door opens, [of], which it
/// shows as its Work or its Files say, [shows]; a review, [review], with
/// what shows beside it, [reviewShows], how many times you picked where it
/// goes, [reviewGoes], and whether its threads stand open, [reviewThreads],
/// as a page's do; and the opening of a review the server is answering,
/// [reviewing] (A132), over what it held. A review of a project's Code's
/// own panel has no [of]: its ‹ goes back to Code's Work under it.
@immutable
class CodeHeld {
  const CodeHeld({
    this.of,
    this.shows = CodeShows.work,
    this.review,
    this.reviewShows = const PageList(),
    this.reviewGoes = 0,
    this.reviewThreads = false,
    this.reviewing,
    this.from,
  });

  final ChatId? of;

  /// The chat whose Code door gave [review] the window in the project's
  /// Code, which Collapse docks it back beside, in that door (round 4's
  /// rule 2); null for one opened anywhere else.
  final ChatId? from;
  final CodeShows shows;
  final PageId? review;
  final PageShows reviewShows;
  final int reviewGoes;
  final bool reviewThreads;
  final ReviewAsked? reviewing;

  /// Whether it holds something: a chat's code, a review, or one on its
  /// way.
  bool get holds => of != null || review != null || reviewing != null;

  /// It, with what's given in its place.
  CodeHeld _with({
    CodeShows? shows,
    PageShows? reviewShows,
    bool? reviewThreads,
    Object? reviewing = _kept,
  }) => CodeHeld(
    of: of,
    shows: shows ?? this.shows,
    review: review,
    reviewShows: reviewShows ?? this.reviewShows,
    reviewGoes: reviewGoes,
    reviewThreads: reviewThreads ?? this.reviewThreads,
    reviewing: identical(reviewing, _kept)
        ? this.reviewing
        : reviewing as ReviewAsked?,
    from: from,
  );

  /// It holding [review], going back to [of]'s work, what [shows] names
  /// beside it, the review on its way it held gone; given the window [from]
  /// a chat's door, or still the one it was.
  CodeHeld _reviewing(
    PageId review, {
    required ChatId? of,
    required PageShows shows,
    ChatId? from,
  }) => CodeHeld(
    of: of,
    shows: this.shows,
    review: review,
    reviewShows: shows,
    reviewGoes: reviewGoes + 1,
    reviewThreads: shows is! PageList,
    from: from ?? (of == null && review == this.review ? this.from : null),
  );

  /// It holding [of]'s code, its work or its files, in place of the review
  /// it held.
  CodeHeld _listing(ChatId of) =>
      CodeHeld(of: of, shows: of == this.of ? shows : CodeShows.work);

  /// It holding [of]'s work, as a review's ‹ goes back to it.
  CodeHeld _working(ChatId of) => CodeHeld(of: of);

  /// What [_with] keeps as it was.
  static const _kept = Object();

  @override
  bool operator ==(Object other) =>
      other is CodeHeld &&
      other.of == of &&
      other.shows == shows &&
      other.review == review &&
      other.from == from &&
      other.reviewShows == reviewShows &&
      other.reviewGoes == reviewGoes &&
      other.reviewThreads == reviewThreads &&
      other.reviewing == reviewing;

  @override
  int get hashCode => Object.hash(
    of,
    shows,
    review,
    reviewShows,
    reviewGoes,
    reviewThreads,
    reviewing,
    from,
  );
}

/// Where a page in the panel stands (A54): its state, by its address, as
/// `#d-card`, or empty at its start; how far down it is; and whether its
/// list shows over it.
@immutable
class PageSpot {
  const PageSpot({this.address = '', this.y = 0, this.listOpen = false});

  final String address;
  final double y;
  final bool listOpen;

  @override
  bool operator ==(Object other) =>
      other is PageSpot &&
      other.address == address &&
      other.y == y &&
      other.listOpen == listOpen;

  @override
  int get hashCode => Object.hash(address, y, listOpen);
}

/// What the side panel shows (shell.md, *One side panel*; navigation.md):
/// a decision or a chat's list of decisions, under Decisions, a page its
/// agent draws, a web page by its address or a chat's list of pages, under
/// Pages, or nothing while it is closed; which of them shows, while it
/// holds both, each kind keeping where you were in it;
/// whether Expand gave it the whole window;
/// whether, expanded, the decision's thread shows as a column on its right
/// (the decisions page's expanded state, How it behaves 5); the newest
/// version of the decision you had seen as it opened; whether it shows the
/// decision, its history or one of its versions; what the page's column
/// shows, and how many times you picked where the page goes; whether,
/// docked, the page's threads stand beside it; and where the page opens, as
/// the window that handed the panel over left it.
@immutable
class SidePanel {
  const SidePanel({
    this.decision,
    this.expanded = false,
    this.thread = false,
    this.seenAtOpen,
    this.page = PanelPage.decision,
    this.version,
    this.agentPage,
    this.kind = PanelKind.decisions,
    this.pageShows = const PageList(),
    this.pageGoes = 0,
    this.pageThreads = false,
    this.pagesOf,
    this.spot,
    this.webPage,
    this.webFrom,
    this.decisionsOf,
    this.threadsOf,
    this.threadShows = const ThreadList(),
    this.threadsOpen = const {},
    this.code = const CodeHeld(),
    this.terminalsOf,
    this.routines,
  });

  /// The decision it holds, or null while it holds none.
  final DecisionId? decision;

  /// The chat whose decisions Decisions lists, from the chat's Decisions
  /// (navigation.md, *A door is its list*); null while it holds a decision,
  /// whose way back is the trail's ([trailProvider]).
  final ChatId? decisionsOf;

  final bool expanded;

  /// Whether the expanded decision's thread column is open.
  final bool thread;

  /// The newest version of [decision] you had seen as it opened, its row's
  /// then: what a patch after it changed stays marked as changed until you
  /// leave the decision, though the window tells the server you saw the
  /// rest (decisions-app.md, A37's answer 1). Null while the window didn't
  /// know.
  final int? seenAtOpen;

  /// What it shows of [decision].
  final PanelPage page;

  /// The version Show opened, while [page] is [PanelPage.version].
  final int? version;

  /// The page of Ruddr's it holds, at its head's left, or null while it
  /// holds none: on screen while it holds no [webPage], and beside the
  /// site on screen while it does (live.md, *Round 2: the head beside the
  /// page*; web-nav/p2 D).
  final PageId? agentPage;

  /// The kind you went to, of those it has something for.
  final PanelKind kind;

  /// What [agentPage]'s column shows.
  final PageShows pageShows;

  /// How many times you picked where the page goes: each pick, of a row, a
  /// dot or a marker, takes the page to its element again.
  final int pageGoes;

  /// Whether [agentPage]'s threads stand in the margin beside it, docked
  /// or given the window (decisions.md, *A note is its thread, beside its
  /// element*; L57, A78): from Threads, a thread or a question picked to
  /// show, or a new note, until Threads again or Escape. The margin takes
  /// its width from the page meanwhile, the panel keeping its own (L95).
  final bool pageThreads;

  /// The chat whose pages Pages lists (design page 9, *The chat's pages*):
  /// in [agentPage]'s place while it holds none, and the
  /// list [agentPage] was picked from, which its bar goes back to, while it
  /// holds one. Null for a page opened from anywhere else, which goes back
  /// to a chat's list all the same ([pagesBackOf]).
  final ChatId? pagesOf;

  /// Where [agentPage] opens, as the window Reopen replaced left it (A54),
  /// or as the chat area left it to show another's panel (A60), rather than
  /// at what [pageShows] names; null for a page opened since. What the panel
  /// shows next forgets it.
  final PageSpot? spot;

  /// The site Pages shows, by its address as its own links last took it
  /// (decisions.md, *Any page by its address*), its tab among its chat's
  /// sites beside [agentPage]; null while it shows the page, or holds
  /// neither.
  final Uri? webPage;

  /// The chat [webPage] was opened from, which the panel's head names, as
  /// it names a page's; with no [webPage], the chat a new page is asked for
  /// in, alone ([newPageOf]); null for none.
  final ChatId? webFrom;

  /// The chat whose threads Threads holds (threads.md), and what it shows
  /// of them; null for none.
  final ChatId? threadsOf;
  final ThreadShows threadShows;

  /// The other threads that stand open whole in their cards among them, in
  /// the side panel: each you were in as you opened another (threads.md;
  /// small-r3/p2 A), until you fold it, write a new thread from a message, or
  /// leave Threads. The phone, which opens one at a time, shows none.
  final Set<ChatThreadId> threadsOpen;

  /// What Code holds (A156): a chat's code, a review, and the opening of
  /// one the server is answering (A132; loading.md), over what Code held,
  /// which shows again should the server refuse it, its chat's agent's
  /// face in its place once it has been on its way a while, until the
  /// review opens.
  final CodeHeld code;

  /// The chat whose door's terminals Terminals holds (A257; terminal.md,
  /// *A chat's own terminals*), its own and its team's, which tab shows
  /// as [shownTerminalsProvider] keeps it; null for none.
  final ChatId? terminalsOf;

  /// The chat whose routines Routines holds, and the one of them opened, by
  /// its name, which is its own there; none for what its door opens on, its
  /// list, or its only one (routines.md, *In its chat*). Null for no chat.
  final ({ChatId of, String? name})? routines;

  /// The review on its way, while Code shows, a chat's or a PR's, which no
  /// chat holds ([ReviewAsked.chat]).
  ReviewAsked? get reviewAsked =>
      shows == PanelKind.code ? code.reviewing : null;

  /// The chat whose review is on its way, while Code shows.
  ChatId? get reviewShown => reviewAsked?.chat;

  /// The review that shows, while Code does, with none on its way over it.
  PageId? get reviewPageShown =>
      shows == PanelKind.code && code.reviewing == null ? code.review : null;

  /// The chat whose Code door gave its review the window, in the project's
  /// Code ([CodeHeld.from]), while Code shows: the window's body still has
  /// it in that chat's panel. Null for any other.
  ChatId? get givenBy =>
      shows == PanelKind.code && code.review != null ? code.from : null;

  /// This, a chat's panel, its Code showing what the project's, [given] the
  /// window, does, the rest as it was ([givenBy]): docked as it was, so
  /// that nothing behind its Code builds again for the window its Code has
  /// ([whole]).
  SidePanel giving(SidePanel given) =>
      _showing(kind: PanelKind.code, code: given.code);

  /// Whether it has the whole window: [expanded], or its Code given it, the
  /// rest of it docked as it stood ([givenBy]; A353).
  bool get whole => expanded || givenBy != null;

  /// The chat whose code shows, its work or its files, while Code does
  /// and holds no review, nor one on its way.
  ChatId? get codeShown =>
      shows == PanelKind.code && code.review == null && code.reviewing == null
      ? code.of
      : null;

  /// The chat whose code's Files show, while Code shows its code ([codeShown])
  /// on Files.
  ChatId? get codeFilesShown =>
      code.shows == CodeShows.files ? codeShown : null;

  /// What shows beside the page or the review that shows: a page's
  /// [pageShows], a review's under Code ([CodeHeld.reviewShows]; A156).
  PageShows get shownBesidePage =>
      reviewPageShown != null ? code.reviewShows : pageShows;

  /// The chat a new page is asked for in alone under Pages, with none of
  /// the chat's live pages under it, as Ctrl+T asks for one where the panel
  /// shows none ([SidePanelNotifier.askNewPage]; live.md, *A new page*):
  /// [webFrom], while it holds no page or web page.
  ChatId? get newPageOf =>
      agentPage == null && webPage == null ? webFrom : null;

  /// Whether Pages has something: a page, a web page, a new page asked for
  /// alone, or a chat's list.
  bool get hasPages =>
      agentPage != null ||
      webPage != null ||
      newPageOf != null ||
      pagesOf != null;

  /// Whether Decisions has something: a decision, or a chat's list.
  bool get hasDecisions => decision != null || decisionsOf != null;

  /// Whether Threads has something: a chat's threads.
  bool get hasThreads => threadsOf != null;

  /// Whether Code has something: a chat's code, a review, or one on its
  /// way.
  bool get hasCode => code.holds;

  /// Whether Terminals has something: a chat's terminals.
  bool get hasTerminals => terminalsOf != null;

  /// Whether Routines has something: a chat's routines.
  bool get hasRoutines => routines != null;

  /// The kinds it has something for.
  Set<PanelKind> get held => {
    if (hasPages) PanelKind.pages,
    if (hasDecisions) PanelKind.decisions,
    if (hasThreads) PanelKind.threads,
    if (hasCode) PanelKind.code,
    if (hasTerminals) PanelKind.terminals,
    if (hasRoutines) PanelKind.routines,
  };

  /// Whether it is open: it holds a decision, a chat's decisions, a page, a
  /// web page, a chat's pages, a chat's threads, what Code holds, or a
  /// chat's terminals or routines.
  bool get open => held.isNotEmpty;

  /// The kind that shows: the one gone to, while it has something, else
  /// another that has: Pages, Decisions, Threads, Code, Terminals, then
  /// Routines.
  PanelKind get shows => switch (kind) {
    PanelKind.pages when hasPages => PanelKind.pages,
    PanelKind.decisions when hasDecisions => PanelKind.decisions,
    PanelKind.threads when hasThreads => PanelKind.threads,
    PanelKind.code when hasCode => PanelKind.code,
    PanelKind.terminals when hasTerminals => PanelKind.terminals,
    PanelKind.routines when hasRoutines => PanelKind.routines,
    _ when hasPages => PanelKind.pages,
    _ when hasThreads && !hasDecisions => PanelKind.threads,
    _ when hasCode && !hasDecisions => PanelKind.code,
    _ when hasTerminals && !hasDecisions => PanelKind.terminals,
    _ when hasRoutines && !hasDecisions => PanelKind.routines,
    _ => PanelKind.decisions,
  };

  /// The chat whose threads show, while Threads does.
  ChatId? get threadsShown => shows == PanelKind.threads ? threadsOf : null;

  /// The chat whose terminals show, while Terminals does.
  ChatId? get terminalsShown =>
      shows == PanelKind.terminals ? terminalsOf : null;

  /// The chat whose routines show, while Routines does.
  ChatId? get routinesShown =>
      shows == PanelKind.routines ? routines?.of : null;

  /// The page on screen, while Pages shows it rather than a site.
  PageId? get pageShown =>
      shows == PanelKind.pages && webPage == null ? agentPage : null;

  /// The web page that shows, while Pages does.
  Uri? get webShown => shows == PanelKind.pages ? webPage : null;

  /// The chat whose list of pages shows, while Pages does and it holds no
  /// page or web page.
  ChatId? get pagesShown =>
      shows == PanelKind.pages && agentPage == null && webPage == null
      ? pagesOf
      : null;

  /// The decision that shows, while Decisions does.
  DecisionId? get decisionShown =>
      shows == PanelKind.decisions ? decision : null;

  /// The chat whose list of decisions shows, while Decisions does.
  ChatId? get decisionsShown =>
      shows == PanelKind.decisions ? decisionsOf : null;

  /// It as it is, its page to open where [spot] says, as the chat area or a
  /// window left it (A54, A60), or at what it shows of it when [spot] is
  /// null; but for its [threadsOpen], which fold. As the chat area leaves
  /// it, [left], the card you were in folds with them, so that only the
  /// threads that wait on you stand open as you come back (threads.md;
  /// small-r3/p2 A); a thread given the whole panel stays so.
  SidePanel at(PageSpot? spot, {bool left = false}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: kind,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    spot: spot,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: switch (threadShows) {
      ThreadFocus(panel: false) when left => const ThreadList(),
      final shows => shows,
    },
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  @override
  bool operator ==(Object other) =>
      other is SidePanel &&
      other.decision == decision &&
      other.expanded == expanded &&
      other.thread == thread &&
      other.seenAtOpen == seenAtOpen &&
      other.page == page &&
      other.version == version &&
      other.agentPage == agentPage &&
      other.kind == kind &&
      other.pageShows == pageShows &&
      other.pageGoes == pageGoes &&
      other.pageThreads == pageThreads &&
      other.pagesOf == pagesOf &&
      other.spot == spot &&
      other.webPage == webPage &&
      other.webFrom == webFrom &&
      other.decisionsOf == decisionsOf &&
      other.threadsOf == threadsOf &&
      other.threadShows == threadShows &&
      setEquals(other.threadsOpen, threadsOpen) &&
      other.code == code &&
      other.terminalsOf == terminalsOf &&
      other.routines == routines;

  @override
  int get hashCode => Object.hash(
    decision,
    expanded,
    thread,
    seenAtOpen,
    page,
    version,
    agentPage,
    kind,
    pageShows,
    pageGoes,
    pageThreads,
    pagesOf,
    spot,
    webPage,
    webFrom,
    decisionsOf,
    threadsOf,
    Object.hash(
      threadShows,
      Object.hashAllUnordered(threadsOpen),
      code,
      terminalsOf,
      routines,
    ),
  );
}

/// The chat whose pages a page or a web page in [panel], [owner]'s, goes
/// back to, by its bar's back arrow, a web page's Back once its site can't
/// go back, or the chat's Pages (shell.md, *One side panel*; L60, L62;
/// navigation.md, *A door is its list*): the list
/// it was picked from, or else, in a chat's panel, that chat's, however it
/// opened, from its line or card in the chat, from Needs you or by Reopen;
/// in another's, as a project view's, [pageChat]'s, the chat its page
/// belongs to. Null for a web page there, and for a page in a project's
/// Code, which goes back to Code ([pagesBackToView]). The phone's Back goes
/// there too, a page standing over that list (A79).
ChatId? pagesBackOf(SidePanel panel, Object? owner, {ChatId? pageChat}) =>
    panel.pagesOf ??
    (owner is ChatId
        ? owner
        : pagesBackToView(owner)
        ? null
        : pageChat);

/// The chat whose sites stand in the head of [panel], [owner]'s, beside
/// the page of Ruddr's it holds or as the site on screen (live.md, *Round
/// 2: the head beside the page*): the chat its site was opened from, else,
/// in a chat's panel, that chat, else [pageChat], the chat its page belongs
/// to.
ChatId? sitesChatOf(SidePanel panel, Object? owner, {ChatId? pageChat}) =>
    panel.webFrom ?? (owner is ChatId ? owner : pageChat);

/// Whether a page in [owner]'s panel goes back to what the chat area shows
/// under it, the panel closing, rather than to a chat's pages: a review a
/// row of a project's Code opened, whose ‹ returns to Code (A115), once it
/// has given the panel its width back (L167), or a PR's row in its PRs,
/// whose ‹ returns to the lane where you left it (github-prs/p3 A), or an
/// issue's PR badge in its Issues, whose ‹ returns to the list (A400).
bool pagesBackToView(Object? owner) =>
    owner is (Object?, ProjectPage) &&
    (owner.$2 == ProjectPage.code ||
        owner.$2 == ProjectPage.pullRequests ||
        owner.$2 == ProjectPage.issues);

/// Where Escape goes up to from a page, one level at a time (navigation.md,
/// *‹ goes up one level*; A79); the page bar's ‹ leaves the page from any
/// of them (L115).
enum PageUp {
  /// From a question or a focused thread in the margin, to its cards.
  toThreads,

  /// From the cards in the margin, to the page alone.
  toPage,

  /// From the page, to the chat's pages.
  toPages,
}

/// Where a page showing [shows] beside it, its threads in the margin while
/// [threads], goes up to ([PageUp]).
PageUp pageUpOf(PageShows shows, {required bool threads}) => switch (shows) {
  PageList() when threads => PageUp.toPage,
  PageList() => PageUp.toPages,
  _ => PageUp.toThreads,
};

/// What a side panel belongs to (shell.md, *One side panel*; A60): what the
/// chat area shows, each with a panel of its own. A chat, by its id; a new
/// chat, by its key until its agent starts; one of a project's views, by
/// its project and the view; or nothing, null, while it shows none.
final panelOwnerProvider = Provider<Object?>((ref) {
  final draft = ref.watch(newChatProvider);
  if (draft != null) return draft.started ?? draft.key;
  if (ref.watch(openPageProvider) case (final project, final page)) {
    return (project.id, page);
  }
  return ref.watch(openChatIdProvider);
});

/// The side panels a window opens with, by what each belongs to, which
/// `main` sets from what started the app: each chat's, as the last window
/// kept them or a Reopen handed them over (A54, A60, A490), or none.
final startPanelsProvider = Provider<Map<Object?, SidePanel>>(
  (ref) => const {},
);

/// Every side panel, by what it belongs to ([panelOwnerProvider]): those
/// the window opens with ([startPanelsProvider]), then each as it was left.
/// One that holds nothing isn't kept. Leaving one that holds a page keeps
/// where the page stands, for it to open there again as you come back
/// (A54's spots).
final sidePanelsProvider =
    NotifierProvider<SidePanels, Map<Object?, SidePanel>>(SidePanels.new);

class SidePanels extends Notifier<Map<Object?, SidePanel>> {
  /// The reviews on their way, by the panel each was asked in, the chat's
  /// or Code's (A132; SPEC §12.5): one lands only while that panel still
  /// holds it, the newest asked there.
  late final _reviews = KeyedReads<Object?>(
    (owner) => state[owner]?.code.reviewing,
  );

  @override
  Map<Object?, SidePanel> build() {
    ref.listen(panelOwnerProvider, (left, _) => _leave(left));
    // A review is never a page (A156): one a panel holds as a page, as
    // Reopen handed it over or before its row said it's a review, moves to
    // Code once its row comes, from the server's list or its chat's model.
    void reviewsToCode() {
      for (final MapEntry(key: owner, value: panel) in state.entries) {
        _put(owner, panel);
      }
    }

    ref.listen(agentPagesProvider, (_, _) => reviewsToCode());
    ref.listen(liveChatModelsProvider, (_, _) => reviewsToCode());
    final start = ref.read(startPanelsProvider);
    if (start.isEmpty) return const {};
    // What the window it replaced showed that has gone since goes, as near
    // as it stands, once the window reads the server's first lists (A54).
    _onFirst(agentPagesProvider, (pages) {
      bool gone(PageId? id) =>
          id != null && !pages.any((each) => each.id == id);
      for (final MapEntry(key: owner, value: started) in start.entries) {
        var panel = state[owner];
        if (panel == null) continue;
        if (started.agentPage == panel.agentPage && gone(panel.agentPage)) {
          panel = panel._withoutPage(owner);
        }
        // A review goes back to the chat's work, as its ‹ does (A490).
        if (started.code.review == panel.code.review &&
            gone(panel.code.review)) {
          panel = panel._withoutReview();
        }
        _put(owner, panel);
      }
    });
    _onFirst(decisionsProvider, (decisions) {
      bool gone(DecisionId? id) =>
          id != null && !decisions.any((each) => each.id == id);
      for (final MapEntry(key: owner, value: started) in start.entries) {
        var panel = state[owner];
        if (panel == null) continue;
        if (panel.decision case final id?
            when started.decision == id && gone(id)) {
          panel = panel._withoutDecision(
            ref.read(trailProvider.notifier).of((holder: owner, id: id)).from,
          );
        }
        if (panel.pageShows case PageQuestionShows(
          :final question,
        ) when started.pageShows == panel.pageShows && gone(question)) {
          panel = panel._showing(pageShows: const PageList());
        }
        _put(owner, panel);
      }
    });
    return {
      for (final MapEntry(key: owner, value: panel) in start.entries)
        owner: _asCode(owner, panel),
    };
  }

  /// Calls [then] with [list]'s first list, once it comes.
  void _onFirst<T>(
    StreamProvider<List<T>> list,
    void Function(List<T> first) then,
  ) {
    ProviderSubscription<AsyncValue<List<T>>>? heard;
    heard = ref.listen(list, (_, next) {
      final first = next.value;
      if (first == null || heard == null) return;
      heard?.close();
      heard = null;
      then(first);
    });
  }

  /// Keeps [panel] as [owner]'s, a review it holds as a page under Code
  /// ([_asCode]); one that holds nothing goes.
  void _put(Object? owner, SidePanel given) {
    final panel = _asCode(owner, given);
    if (state[owner] == panel) return;
    if (state[owner]?.decision case final left? when left != panel.decision) {
      ref.read(trailProvider.notifier).left((holder: owner, id: left));
    }
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != owner) key: value,
      if (panel.open) owner: panel,
    };
  }

  /// Shows [was] in [owner]'s panel again, in place of [shown], which what
  /// you pressed opened and the server refused (A519), unless you went
  /// elsewhere in it meanwhile.
  void backTo(
    Object? owner, {
    required SidePanel shown,
    required SidePanel was,
  }) {
    if (state[owner] == shown) _put(owner, was);
  }

  /// [panel], [owner]'s, with the page it holds under Code once its row
  /// says it's a review, which is never a page (A156); else as it is.
  SidePanel _asCode(Object? owner, SidePanel panel) {
    final page = panel.agentPage;
    if (page == null) return panel;
    // A review no chat holds stands where its PR's row opened it, in no
    // chat's panel (S567).
    return switch (ref.read(agentPageProvider(page))) {
      AgentPage(review: true, :final chat?) => panel._reviewToCode(owner, chat),
      _ => panel,
    };
  }

  /// Lets go of [chat]'s terminals in [owner]'s panel, their last one gone
  /// (A257), whether it shows now, waits warm, or was left: it closes while
  /// it shows them, as ending the last one closes it, and otherwise keeps
  /// what it shows, Terminals no longer among what it holds.
  void dropTerminals(Object? owner, ChatId chat) {
    final panel = state[owner];
    if (panel == null || panel.terminalsOf != chat) return;
    _put(
      owner,
      panel.shows == PanelKind.terminals
          ? const SidePanel()
          : panel._withoutTerminals(),
    );
  }

  /// Lets go of [chat]'s routines in [owner]'s panel, its last one gone, as
  /// [dropTerminals] does of its terminals.
  void dropRoutines(Object? owner, ChatId chat) {
    final panel = state[owner];
    if (panel == null || panel.routines?.of != chat) return;
    _put(
      owner,
      panel.shows == PanelKind.routines
          ? const SidePanel()
          : panel._withoutRoutines(),
    );
  }

  /// Keeps the one of [chat]'s routines that [owner]'s panel shows opened,
  /// [name], or none for their list, as the panel's own: a chat with one
  /// alone opens it, and goes on showing it as another is set.
  void settleRoutine(Object? owner, ChatId chat, String? name) {
    final panel = state[owner];
    if (panel?.routines case (
      :final of,
      name: final was,
    ) when of == chat && was != name) {
      _put(
        owner,
        panel!._holdingRoutines(
          (of: chat, name: name),
          kind: panel.kind,
          expanded: panel.expanded,
        ),
      );
    }
  }

  /// Keeps where the page in [owner]'s panel stands as the chat area leaves
  /// it, as its pane last heard it, for the page to open there as you come
  /// back: its state, as far down, and its threads open or not. Its cards in
  /// Threads fold, the one you were in too ([SidePanel.at]).
  void _leave(Object? owner) {
    final left = state[owner];
    if (left == null) return;
    final page = left.agentPage;
    final spot = page == null ? null : ref.read(pageSpotsProvider).here(page);
    SidePanel leaving(SidePanel panel) => panel.at(
      panel.agentPage == page ? spot ?? panel.spot : panel.spot,
      left: true,
    );
    if (leaving(left) == left) return;
    // Kept after what read the owner, which may be the window building.
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      if (state[owner] case final panel?) _put(owner, leaving(panel));
    });
  }
}

/// The side panel of what the chat area shows ([panelOwnerProvider]), as
/// it was left there, or closed: each chat has its own, and so do a new
/// chat and a project's views (shell.md, *One side panel*; A60). What
/// opens in it opens in that one's.
final sidePanelProvider = NotifierProvider<SidePanelNotifier, SidePanel>(
  SidePanelNotifier.new,
);

class SidePanelNotifier extends Notifier<SidePanel> {
  @override
  SidePanel build() {
    final owner = ref.watch(panelOwnerProvider);
    return ref.watch(
      sidePanelsProvider.select((panels) => panels[owner] ?? const SidePanel()),
    );
  }

  /// Shows [panel] as the panel of what the chat area shows.
  set _panel(SidePanel panel) => ref
      .read(sidePanelsProvider.notifier)
      ._put(ref.read(panelOwnerProvider), panel);

  /// Shows [decision] itself, beside the chat or, expanded, still over the
  /// window, its thread's column as it was. One it shows already keeps what
  /// you had seen of it as it opened. A page's question opens its page
  /// instead, the question beside the drawing (decisions.md, *Questions as
  /// decisions on the page*). It goes back to where it was opened [from],
  /// the chat area under the panel unless given ([trailProvider]; L175).
  /// [atThread], it brings its thread's newest reply into sight, as a chip
  /// of a chat's answers does (A236): expanded, its thread's column opens,
  /// and docked, its view goes to its foot ([footAsksProvider]).
  ///
  /// It's your click on [decision], or on what names it, so a page's
  /// question opens its page as your click does ([openPage]); where the
  /// panel goes by itself, it's [bring].
  ///
  /// On the phone each thing it opens stands on a screen of its own, over
  /// the one that showed ([PhoneLine.opening]).
  void open(DecisionId decision, {Place? from, bool atThread = false}) =>
      ref.opening(
        () => _show(
          decision,
          openPage,
          how: Opened(from ?? AreaPlace(ref.read(panelOwnerProvider))),
          atThread: atThread,
        ),
      );

  /// Shows [decision] as [open] does, as the panel goes to it by itself,
  /// along with the chat you clicked for ([landOnCard]). A page's question
  /// brings its page ([bringPage]).
  void bring(DecisionId decision) => _show(
    decision,
    bringPage,
    how: Opened(AreaPlace(ref.read(panelOwnerProvider))),
  );

  /// Shows [decision], open as [how] says, a page's question going to its
  /// page by [toPage].
  void _show(
    DecisionId decision,
    void Function(PageId page, {PageShows shows}) toPage, {
    required Opened how,
    bool atThread = false,
  }) {
    if (atThread) {
      ref.read(footAsksProvider.notifier).ask(decisionThread(decision));
    }
    final row = ref
        .read(decisionsProvider)
        .value
        ?.where((each) => each.id == decision)
        .firstOrNull;
    if (row != null && row.onPage) {
      final page = ref
          .read(agentPagesProvider)
          .value
          ?.where(
            (each) => each.project == row.project && each.topic == row.topic,
          )
          .firstOrNull;
      if (page != null) {
        return toPage(page.id, shows: PageQuestionShows(decision));
      }
    }
    ref.read(trailProvider.notifier).opened((
      holder: ref.read(panelOwnerProvider),
      id: decision,
    ), how);
    _panel = SidePanel(
      decision: decision,
      expanded: state.expanded,
      thread: atThread || state.thread,
      seenAtOpen: decision == state.decision
          ? state.seenAtOpen
          : row?.seenVersion,
      agentPage: state.agentPage,
      pageShows: state.pageShows,
      pageGoes: state.pageGoes,
      pageThreads: state.pageThreads,
      pagesOf: state.pagesOf,
      webPage: state.webPage,
      webFrom: state.webFrom,
      threadsOf: state.threadsOf,
      threadShows: state.threadShows,
      code: state.code,
      terminalsOf: state.terminalsOf,
      routines: state.routines,
    );
  }

  /// Whether [decision] is a question of the page the panel shows.
  bool onPageShown(DecisionId decision) => switch (state.pageShown) {
    final page? =>
      ref
          .read(pageQuestionsProvider(page))
          .any((question) => question.id == decision),
    null => false,
  };

  /// The questions of [page] on you but [answered].
  List<Decision> _leftOnPage(PageId page, Decision answered) => [
    for (final question in ref.read(pageQuestionsProvider(page)))
      if (question.onYou && question.id != answered.id) question,
  ];

  /// Whether a question on you is left on the page the panel shows, but
  /// [answered], for an answer to pass on to there.
  bool leftOnPage(Decision answered) => switch (state.pageShown) {
    final page? => _leftOnPage(page, answered).isNotEmpty,
    null => false,
  };

  /// Passes on from [answered], a question of the page the panel shows,
  /// which the server just took your answer [answer] to (design page 2's
  /// round 2, rpage; navigation.md, *Your answer passes on where you opened
  /// it*): the panel stays on the page, at the question after it in page
  /// order that is on you, Not blocking ones included, or past the last,
  /// the first, as the page goes to it. With none left it goes back to the
  /// page's threads, as its ‹ does, not waiting on its agent's reply (the
  /// owner, 2026-11-20; L180). What passed shows as a band over the next
  /// one ([passedOnProvider]). It passes on in the frame you answer
  /// (A425), but with none left, unless [leaves], stays until the server
  /// takes it, so that a refusal is said where you are.
  bool passOnPage(Decision answered, String answer, {bool leaves = true}) {
    final page = state.pageShown;
    if (page == null) return false;
    final order = ref.read(pageReadingProvider(page)).questions;
    int inOrder(DecisionId id) => order[id] ?? 1 << 30;
    final left = _leftOnPage(page, answered)
      ..sort((a, b) => inOrder(a.id).compareTo(inOrder(b.id)));
    if (left.isEmpty) {
      if (leaves) focusOnPage(const PageList());
      return leaves;
    }
    final at = inOrder(answered.id);
    final next = left.firstWhere(
      (question) => inOrder(question.id) > at,
      orElse: () => left.first,
    );
    showOnPage(PageQuestionShows(next.id));
    ref.read(passedOnProvider.notifier).state = PassedOn(
      answered: answered,
      answer: answer,
      to: next.id,
      left: left.length,
      onPage: true,
    );
    return true;
  }

  /// Passes on from [answered], which the server just took your answer
  /// [answer] to (design page 2's round 2, p2), while the panel shows it:
  /// to the next one on you in the place you opened it ([placeOf],
  /// [nextOnYou]), in this same panel; on a page, as [passOnPage] does.
  /// With none left there, a lone one too, it goes back where it was opened
  /// from, as its ‹ does ([leave]): to the chat's decisions it was picked
  /// from, else the panel closing, the chat or the project's view showing;
  /// as the server takes the answer, not waiting on its agent's reply (the
  /// owner, 2026-11-20: "whenever I answer a decision, the panel keeps
  /// opened in front of me until the agent acknowledges"; navigation.md,
  /// *Your answer passes on where you opened it*; L180). What passed shows
  /// as a band over the next one ([passedOnProvider]). It passes on in the
  /// frame you answer (A425), but with none left, unless [leaves], it stays
  /// until the server takes it, so that a refusal is said where you are.
  /// Whether it passed on, or left.
  bool passOn(Decision answered, String answer, {bool leaves = true}) {
    final shown = state;
    if (shown.pageShown != null &&
        shown.pageShows == PageQuestionShows(answered.id)) {
      return passOnPage(answered, answer, leaves: leaves);
    }
    if (shown.decisionShown != answered.id ||
        shown.page != PanelPage.decision) {
      return false;
    }
    return passesOn(
      ref.read,
      answered,
      answer,
      holder: ref.read(panelOwnerProvider),
      leaves: leaves,
      back: leave,
      shows: (next, how) => _show(next, bringPage, how: how),
    );
  }

  /// Shows the site at [url] under Pages, in place of the list it held
  /// (decisions.md, *Any page by its address*; navigation.md, *One door per
  /// kind*), its tab beside the page of Ruddr's it holds, which stays at
  /// the head's left (live.md, *Round 2: the head beside the page*;
  /// web-nav/p2 D), docked beside the chat unless the panel has the window
  /// already; [from], the chat it was opened from, whose sites stand in the
  /// head. It shows [from]'s current live page ([openLivePage]), the one at
  /// [url] once none is (L105).
  void openWeb(Uri url, {ChatId? from}) =>
      ref.opening(() => _web(url, from, keepsPage: true));

  /// Asks for a new page in [chat] alone under Pages ([SidePanel.newPageOf]),
  /// in place of what it held, as a web page opens, its field in the
  /// panel's head with none of the chat's live pages under it (live.md, *A
  /// new page*; [LiveNewPage.ask]).
  void askNewPage(ChatId chat) =>
      ref.opening(() => _web(null, chat, keepsPage: false));

  /// Shows the page of Ruddr's the panel holds in place of the site on
  /// screen, whose tab stays beside it, as a click on its title does then
  /// (live.md, *Round 2*), or as the last site closes.
  void showPage() {
    if (state.agentPage == null) return;
    _panel = state._showingSite(null, from: state.webFrom);
  }

  /// Closes the page of Ruddr's alone, as its own × does while a site is
  /// open (web-nav/p2 D, the owner: "Otherwise, once opened, it would
  /// exist forever"): the sites stay, the one on screen showing, or, when
  /// the page showed, [site], [from]'s current one. With neither, it stays.
  void closePage({Uri? site, ChatId? from}) {
    final url = state.webPage ?? site;
    if (state.agentPage == null || url == null) return;
    _panel = state._withoutHeldPage(url, from: state.webFrom ?? from);
  }

  /// Shows [owner]'s panel as [panel] again, as it was before a new page
  /// was asked for alone in it ([LiveNewPage.close]).
  void giveBack(Object? owner, SidePanel panel) =>
      ref.read(sidePanelsProvider.notifier)._put(owner, panel);

  /// Pages holding the web page at [url] from [from], beside the page of
  /// Ruddr's it holds when it [keepsPage]; or, with no [url], a new page
  /// asked for alone in [from], what Decisions and Threads hold kept.
  void _web(Uri? url, ChatId? from, {required bool keepsPage}) =>
      _panel = keepsPage
      ? state._showingSite(url, from: from)
      : SidePanel(
          decision: state.decision,
          expanded: state.expanded,
          thread: state.thread,
          seenAtOpen: state.seenAtOpen,
          page: state.page,
          version: state.version,
          kind: PanelKind.pages,
          pageGoes: state.pageGoes,
          webPage: url,
          webFrom: from,
          decisionsOf: state.decisionsOf,
          threadsOf: state.threadsOf,
          threadShows: state.threadShows,
          code: state.code,
          terminalsOf: state.terminalsOf,
          routines: state.routines,
        );

  /// Keeps [url] as where the web page it holds is, as its own links took
  /// it, for Reopen to hand over.
  void webAt(Uri url) {
    if (state.webPage == null || state.webPage == url) return;
    _panel = state._showing(webPage: url);
  }

  /// Opens page [page] under Pages (decisions.md, *The file*),
  /// docked beside the chat unless the panel has the window already, what
  /// [shows] names open beside it, and the page going to its element when
  /// that is a note or a question. Opened from anywhere but a chat's list,
  /// it goes back to the list of the chat whose panel it is in, or, in a
  /// project view's, of the chat it belongs to ([pagesBackOf]).
  ///
  /// It's your click on the page, or on what names it, so on a Linux that
  /// has the app draw no pages it opens in your browser too ([_clicked]);
  /// where the panel goes by itself, it's [bringPage].
  void openPage(PageId page, {PageShows shows = const PageList()}) =>
      ref.opening(() => _clicked(page, shows: shows, pagesOf: null));

  /// Shows page [page] as [openPage] does, as the panel goes to it by itself
  /// ([bring]): it opens in no browser, and where the app draws none, its
  /// place offers to ([PagesElsewhere]; A491).
  void bringPage(PageId page, {PageShows shows = const PageList()}) =>
      _openPage(page, shows: shows, pagesOf: null);

  /// Lists [chat]'s pages under Pages, docked beside the chat, in place of
  /// the page it held (design page 9, *The chat's pages*, How it behaves
  /// 1).
  void listPages(ChatId chat) =>
      ref.opening(() => _panel = state._listing(chat, expanded: false));

  /// Lists [chat]'s decisions under Decisions, in place of the decision it
  /// held (navigation.md, *A door is its list*).
  void listDecisions(ChatId chat) =>
      ref.opening(() => _panel = state._listingDecisions(chat));

  /// Goes through [kind]'s door in [chat]'s header (navigation.md, *A door
  /// is its list, with your place kept*): from the other kind, back to where
  /// you were in it, unless that has ended, as a decision that settled, a
  /// page that went, or a page's question that settled or note that was
  /// resolved, else to its list; within it, or with the panel closed, to
  /// its list.
  void door(ChatId chat, PanelKind kind) {
    final shown = state;
    final within = shown.open && shown.shows == kind;
    final kept =
        !within &&
        switch (kind) {
          PanelKind.pages =>
            shown.hasPages &&
                switch (shown.agentPage) {
                  final page? => _pageStands(page) && _onPageStands(shown),
                  null => true,
                },
          PanelKind.decisions => switch (shown.decision) {
            final decision? => _stillOpen(decision),
            null => shown.decisionsOf != null,
          },
          PanelKind.threads => shown.threadsOf == chat,
          PanelKind.code => shown.code.of == chat,
          PanelKind.terminals => shown.terminalsOf == chat,
          PanelKind.routines => shown.routines?.of == chat,
        };
    if (kept) return choose(kind);
    switch (kind) {
      case PanelKind.pages:
        listPages(chat);
      case PanelKind.decisions:
        listDecisions(chat);
      case PanelKind.threads:
        listThreads(chat);
      case PanelKind.code:
        listCode(chat);
      case PanelKind.terminals:
        showTerminals(chat);
      case PanelKind.routines:
        showRoutines(chat);
    }
  }

  /// Shows [chat]'s routines under Routines, docked beside the chat, the one
  /// named [name] opened when given, as its line in the thread opens it;
  /// else what its door opens on, its list, or its only one (routines.md,
  /// *In its chat*).
  void showRoutines(ChatId chat, {String? name}) =>
      _panel = state._routining(chat, name);

  /// Opens the routine named [name] of those Routines shows, or, with none,
  /// goes back to their list, the panel as wide as it is.
  void openRoutine(String? name) {
    if (state.routines case (:final of, name: _)) {
      _panel = state._routining(of, name, stays: true);
    }
  }

  /// Shows [chat]'s terminals under Terminals, the tab you left showing
  /// ([shownTerminalsProvider]), docked beside the chat (A257; terminal.md,
  /// *A chat's own terminals*).
  void showTerminals(ChatId chat) => _panel = state._terminals(chat);

  /// Shows [chat]'s code under Code, its work or its files as you left
  /// them, docked beside the chat, in place of the review it held (A156).
  void listCode(ChatId chat) => ref.opening(
    () => _panel = state._showing(
      kind: PanelKind.code,
      expanded: false,
      code: state.code._listing(chat),
    ),
  );

  /// Shows [shows] of the chat's code Code holds: its work or its files.
  void showCode(CodeShows shows) {
    if (state.code.of == null) return;
    _panel = state._showing(code: state.code._with(shows: shows));
  }

  /// Opens review [review] under Code, what [shows] names beside it, as a
  /// page's shows beside it, docked beside the chat unless the panel has
  /// the window already (A156): a review is never a page. In a chat's
  /// panel, its ‹ goes back to the chat's work; in a project's Code's, to
  /// Code's Work under it; in another view's, to its own chat's work.
  /// A note it names is your pick of its thread, whose card opens
  /// ([reviewCardProvider]; A213), [alone] in the code's place for one on
  /// a PR's review itself that its row in Threads picked
  /// ([ReviewThreadCard.alone]).
  void openReview(
    PageId review, {
    PageShows shows = const PageList(),
    bool alone = false,
  }) {
    ref.opening(
      () => _panel = state._showing(
        kind: PanelKind.code,
        code: state.code._reviewing(
          review,
          of: _codeOf(state, ref.read(agentPageProvider(review))?.chat),
          shows: shows,
        ),
      ),
    );
    if (shows case PageNoteShows(:final note)) {
      ref
          .read(reviewCardProvider(review).notifier)
          .open(ReviewThreadCard(note, alone: alone));
    }
  }

  /// Closes the card open in the review the panel holds, as the review
  /// goes from it (A213; review.md, *The thread you're in holds still*:
  /// closing the review takes you out of its thread).
  void _closeReviewCard() {
    if (state.code.review case final review?) {
      ref.read(reviewCardProvider(review).notifier).close();
    }
  }

  /// The chat whose work a review in the panel goes back to, as [owner]'s
  /// panel is, the review's own chat [chat]'s in a view's: none in a
  /// project's Code's, whose Work stands under it ([pagesBackToView]).
  ChatId? _codeOf(SidePanel panel, ChatId? chat) {
    final owner = ref.read(panelOwnerProvider);
    if (owner is ChatId) return owner;
    if (pagesBackToView(owner)) return null;
    return panel.code.of ?? chat;
  }

  /// Whether page [page] is a review, as the pages' list holds its row.
  bool _isReview(PageId page) =>
      ref.read(agentPageProvider(page))?.review ?? false;

  /// Goes back from the review to the chat's work Code holds, its Work
  /// whichever of its code it last showed, docked or with the window as the
  /// panel is (review.md, *Round 4*: "‹ goes back to the chat's work");
  /// whether it had one to go back to. A project's Code's review has none:
  /// its Code shows its Work under it, as its ‹ says, for the panel to
  /// close on.
  bool backToCode() {
    _closeReviewCard();
    final chat = state.code.of;
    if (chat == null) {
      if (ref.read(panelOwnerProvider) case (
        final ProjectId project,
        ProjectPage.code,
      )) {
        ref.read(codeShowsProvider(project).notifier).show(CodeShows.work);
      }
      return false;
    }
    _panel = state._showing(code: state.code._working(chat));
    return true;
  }

  /// Gives what Code shows the window in the project's Code (A156; review.md,
  /// *Round 4*: "Expand gives the review the window in the project's
  /// Code"): the review, as a row of its work opens it there, its ‹ back
  /// to Code's Work; else Code's Work or its Files, as the door showed the
  /// chat's, its Files on the chat's worktree. The chat's door keeps its
  /// place for when you come back. Whether its chat had a project to go
  /// to.
  ///
  /// The review given the window is the one that stood in the door, its
  /// picks of where it goes counted on, as Collapse counts them back
  /// ([collapse]): nothing it showed is asked for again, so it goes to
  /// nothing it went to before (A353).
  bool _codeGivenWindow() {
    final held = state.code;
    final chat = held.of;
    final project = chat == null ? null : _projectCodeOf(chat);
    if (project == null) return false;
    final review = held.review;
    if (review == null) {
      if (held.shows == CodeShows.files) _filesGivenWindow(project, chat!);
      ref.read(codeShowsProvider(project).notifier).show(held.shows);
      return true;
    }
    _panel = SidePanel(
      expanded: true,
      kind: PanelKind.code,
      code: CodeHeld(
        review: review,
        reviewShows: held.reviewShows,
        reviewGoes: held.reviewGoes,
        reviewThreads: held.reviewThreads,
        from: chat,
      ),
    );
    return true;
  }

  /// Opens the project of chat [chat] at its Code, as Expand does, and
  /// gives its project; null where it has none to go to.
  ProjectId? _projectCodeOf(ChatId chat) {
    final project = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == chat)
        .firstOrNull
        ?.projectId;
    if (project == null) return null;
    final opened = ref
        .read(railProvider.notifier)
        .openProjectPage(project, ProjectPage.code);
    return opened ? project : null;
  }

  /// Opens the project's Code at its Files on [lines], chat [chat]'s
  /// thread [thread]'s, its card focused, as Expand gives a chat's Files
  /// the window there (threads.md, *A thread on a file's lines says where
  /// it is*): on the phone, the file's screen at its lines. Whether its
  /// chat had a project to go to.
  bool openFilesAt(ChatId chat, FilesLines lines, ChatThreadId thread) {
    var opened = false;
    ref.opening(
      () => opened = _openFilesAt(chat, lines, thread),
      straight: true,
    );
    return opened;
  }

  bool _openFilesAt(ChatId chat, FilesLines lines, ChatThreadId thread) {
    final project = _projectCodeOf(chat);
    if (project == null) return false;
    final places = ref.read(
      filesPlaceProvider((project: project, chat: null)).notifier,
    );
    places
      ..take(
        FilesPlace(worktree: lines.folder, goes: places.state.goes),
        worksIn: chat,
      )
      ..openFile(lines.path, line: lines.first)
      ..focus(thread);
    ref.read(codeShowsProvider(project).notifier).show(CodeShows.files);
    return true;
  }

  /// The project's Files take what chat [chat]'s Code door's show, as Expand
  /// gives them the window (A156; shell.md, *Expand the panel*: the same
  /// content, given the window): the worktree the chat works in, read as
  /// the door reads it once the worktrees are, its file, its folders and
  /// its line.
  void _filesGivenWindow(ProjectId project, ChatId chat) {
    final FilesOf door = (project: project, chat: chat);
    ref
        .read(filesPlaceProvider((project: project, chat: null)).notifier)
        .take(ref.read(filesPlaceProvider(door)), worksIn: chat);
  }

  /// Shows chat [chat]'s threads, as a page's margin (threads.md).
  void listThreads(ChatId chat) =>
      ref.opening(() => _panel = state._threading(chat, const ThreadList()));

  /// Shows [thread], chat [chat]'s, whole in its card, from its line in
  /// the chat, its head or N more; or, [panel], given the whole panel.
  void openThread(ChatId chat, ChatThreadId thread, {bool panel = false}) =>
      ref.opening(
        () =>
            _panel = state._threading(chat, ThreadFocus(thread, panel: panel)),
      );

  /// Puts a new thread's card on top of chat [chat]'s threads, from its
  /// message [from], by its id: Reply in thread's, or Start a thread's on
  /// the [words] you selected in it (docs.md, *A note on words*).
  void replyInThread(ChatId chat, String from, {QuotedWords? words}) =>
      ref.opening(
        () => _panel = state._threading(chat, ThreadReply(from, words: words)),
      );

  /// Shows what [shows] says of the threads Threads holds.
  void showThreads(ThreadShows shows) {
    if (state.threadsOf case final chat?) {
      _panel = state._threading(chat, shows);
    }
  }

  /// Folds the cards of [threads] alone, in a chat's Threads in the side
  /// panel: the one you're in, or others that stand open
  /// ([SidePanel.threadsOpen]).
  void foldThreads(Set<ChatThreadId> threads) {
    final chat = state.threadsOf;
    if (chat == null) return;
    final shown = switch (state.threadShows) {
      ThreadFocus(:final thread) when threads.contains(thread) =>
        state._threading(chat, const ThreadList()),
      _ => state,
    };
    _panel = shown._showing(threadsOpen: shown.threadsOpen.difference(threads));
  }

  /// Whether page [page] is still among the pages, not dropped (S83).
  bool _pageStands(PageId page) =>
      ref
          .read(agentPagesProvider)
          .value
          ?.any((each) => each.id == page && !each.dropped) ??
      false;

  /// Whether what [shown]'s page showed beside it still stands: its
  /// question still open, its note not resolved, or the page alone. A note
  /// of a page whose thread the window hasn't read stands.
  bool _onPageStands(SidePanel shown) => switch (shown.pageShows) {
    PageQuestionShows(:final question) => _stillOpen(question),
    PageNoteShows(:final note) => switch (ref
        .read(pageViewProvider(shown.agentPage!))
        .value) {
      final view? => view.notes.any((each) => each.id == note && each.open),
      null => true,
    },
    PageList() => true,
  };

  /// Whether decision [decision] is still open.
  bool _stillOpen(DecisionId decision) =>
      ref
          .read(decisionsProvider)
          .value
          ?.where((each) => each.id == decision)
          .firstOrNull
          ?.open ??
      false;

  /// Opens page [page], picked from the list that shows, as the panel is:
  /// its bar goes back to the list (How it behaves 2).
  void pickPage(PageId page) => ref.opening(
    () => _clicked(page, shows: const PageList(), pagesOf: state.pagesOf),
  );

  /// Goes back from the page or the web page to the chat's pages
  /// ([pagesBackOf]): the list it was picked from, the list of the chat
  /// whose panel it is in, or, in a project view's, the list of the chat
  /// its page belongs to, docked or with the window as the panel is.
  /// Whether it had one to go back to.
  bool backToPages() {
    final page = state.agentPage;
    final chat = pagesBackOf(
      state,
      ref.read(panelOwnerProvider),
      pageChat: ref
          .read(agentPagesProvider)
          .value
          ?.where((each) => each.id == page)
          .firstOrNull
          ?.chat,
    );
    if (chat == null) return false;
    _panel = state._listing(chat, expanded: state.expanded);
    return true;
  }

  /// Goes back from [decision] to where it was opened from
  /// ([trailProvider]; navigation.md, *‹ goes up one level*; A79, L175): the
  /// chat's decisions it was picked from, docked or with the window as the
  /// panel is, or the chat area, the panel closing.
  void _backFrom(DecisionId decision) => switch (ref
      .read(trailProvider.notifier)
      .of((holder: ref.read(panelOwnerProvider), id: decision))
      .from) {
    DecisionsPlace(:final chat) => listDecisions(chat),
    AreaPlace() => close(),
  };

  /// Leaves what the panel shows for where it came from, as its bar's ‹
  /// does from any depth (L115; the owner, 2026-11-14: "back and Esc are
  /// different"): a decision, its history or a version of it open or not,
  /// for where it was opened from ([_backFrom]; L175); a page, its margin, a
  /// thread, a question or a note being written in it open or not, for its
  /// chat's pages ([backToPages]), the margin and what it holds going with
  /// it, a note's words kept by its box; and, with nowhere to go back to,
  /// the panel closing as ✕ closes it. On the phone, for the screen under it
  /// ([PhoneLine.back]), whatever it is, but for a thread.
  void leave() {
    final shown = state;
    if (!shown.open) return;
    if (shown.shows != PanelKind.threads || shown.threadShows is ThreadList) {
      if (ref.backOnPhone()) return;
    }
    switch (shown.shows) {
      case PanelKind.code when shown.code.reviewing != null:
        _leaveReview();
      case PanelKind.code when shown.code.review != null:
        if (!backToCode()) close();
      case PanelKind.decisions when shown.decision != null:
        _backFrom(shown.decision!);
      case PanelKind.pages
          when shown.agentPage != null || shown.webPage != null:
        if (!backToPages()) close();
      case PanelKind.threads when shown.threadShows is! ThreadList:
        showThreads(const ThreadList());
      case PanelKind.routines when _listsRoutines(shown):
        openRoutine(null);
      case _:
        close();
    }
  }

  /// Goes up one level from what the panel shows, as Escape does
  /// (navigation.md, *‹ goes up one level*; A79): a version to its history,
  /// the history to its decision, the decision to where it was opened from
  /// (L175), the expanded one's thread column no level of its own; on a page, a
  /// question or a focused thread in the margin to its cards, the cards to
  /// the page, and the page, as a web page, to its chat's pages; and a
  /// list, or what has none to go back to, to the chat, the panel closing
  /// as ✕ closes it. Expanded, a step that would take away what it shows
  /// (the decision, the page, the thread given the whole panel or its card,
  /// a list) first brings the panel back to its width, keeping it, as its ‹
  /// does ([collapseOr]; shell.md, *Expand the panel*; L167); a step inside
  /// it (a version, the history, the margin and what it focuses) stays
  /// expanded.
  void up() {
    final shown = state;
    if (!shown.open) return;
    switch (shown.shows) {
      // A review on its way docks first, then is left (A132).
      case PanelKind.code when shown.code.reviewing != null:
        collapseOr(_leaveReview);
      // A review steps up as a page does, then back to the chat's work.
      case PanelKind.code when shown.code.review != null:
        switch (pageUpOf(
          shown.code.reviewShows,
          threads: shown.code.reviewThreads,
        )) {
          case PageUp.toThreads:
            focusOnPage(const PageList());
          case PageUp.toPage:
            closePageThreads();
          case PageUp.toPages:
            collapseOr(() {
              if (!backToCode()) close();
            });
        }
      case PanelKind.decisions when shown.decision != null:
        if (shown.page != PanelPage.decision) return back();
        collapseOr(() => _backFrom(shown.decision!));
      // A site on screen goes up to the chat's Pages, the page of Ruddr's
      // beside it as well (live.md, *Round 2*).
      case PanelKind.pages when shown.webPage != null:
        collapseOr(() {
          if (!backToPages()) close();
        });
      case PanelKind.pages when shown.agentPage != null:
        switch (pageUpOf(shown.pageShows, threads: shown.pageThreads)) {
          case PageUp.toThreads:
            focusOnPage(const PageList());
          case PageUp.toPage:
            closePageThreads();
          case PageUp.toPages:
            collapseOr(() {
              if (!backToPages()) close();
            });
        }
      // ‹ Threads and Escape go up one level: a thread given the whole
      // panel back into its card, a card back among the others
      // (threads.md).
      case PanelKind.threads:
        switch (shown.threadShows) {
          case ThreadFocus(:final thread, panel: true):
            collapseOr(() => showThreads(ThreadFocus(thread)));
          case ThreadFocus() || ThreadReply():
            collapseOr(() => showThreads(const ThreadList()));
          case ThreadList():
            collapseOr(close);
        }
      // A routine opened goes back to their list, where there is one.
      case PanelKind.routines when _listsRoutines(shown):
        openRoutine(null);
      case _:
        collapseOr(close);
    }
  }

  /// Whether the routine [shown] has open came from a list to go back to: a
  /// chat with one alone has none.
  bool _listsRoutines(SidePanel shown) => switch (shown.routines) {
    (:final of, name: _?) =>
      (ref.read(chatRoutinesProvider(of)).value?.length ?? 0) > 1,
    _ => false,
  };

  /// Shows what [shows] names beside the page: the page's list, or a note
  /// or a question, which takes the page to its element, docked or with the
  /// window as the panel is, docked in the margin it stands the threads in.
  /// Beside a review Code shows, the same, a note's card [alone] in the
  /// code's place as [openReview] opens it.
  void showOnPage(PageShows shows, {bool alone = false}) {
    if (state.reviewPageShown case final review?) {
      if (shows is PageList) {
        _panel = state._showing(code: state.code._with(reviewShows: shows));
        ref.read(reviewCardProvider(review).notifier).close();
        return;
      }
      return openReview(review, shows: shows, alone: alone);
    }
    final page = state.agentPage;
    if (page == null) return;
    if (shows is PageList) {
      _panel = state._showing(pageShows: shows);
      return;
    }
    _openPage(page, shows: shows, pagesOf: state.pagesOf);
  }

  /// Shows what [shows] names beside the page where the page is, without
  /// taking it anywhere (L47): a note's card in the margin, focused level
  /// with its element, or none focused. Beside a review, a note is your
  /// pick of its thread, whose card opens, and the list closes the card
  /// open ([reviewCardProvider]; A213).
  void focusOnPage(PageShows shows) {
    if (state.reviewPageShown case final review?) {
      _panel = state._showing(code: state.code._with(reviewShows: shows));
      final cards = ref.read(reviewCardProvider(review).notifier);
      switch (shows) {
        case PageNoteShows(:final note):
          cards.open(ReviewThreadCard(note));
        case PageList():
          cards.close();
        default:
      }
      return;
    }
    if (state.agentPage == null) return;
    _panel = state._showing(pageShows: shows);
  }

  /// Stands the page's threads in the margin beside it, docked or given
  /// the window, the margin taking its width from the page (L57, A78,
  /// L95), as Threads or a new note does.
  void openPageThreads() {
    if (state.reviewPageShown != null) {
      if (state.code.reviewThreads) return;
      _panel = state._showing(code: state.code._with(reviewThreads: true));
      return;
    }
    if (state.agentPage == null || state.pageThreads) return;
    _panel = state._showing(pageThreads: true);
  }

  /// Puts the page's threads away, giving the page its width back, as
  /// Threads again or Escape does: nothing on the page stays focused.
  void closePageThreads() {
    if (state.reviewPageShown case final review?) {
      if (!state.code.reviewThreads) return;
      ref.read(reviewCardProvider(review).notifier).close();
      _panel = state._showing(
        code: state.code._with(
          reviewThreads: false,
          reviewShows: const PageList(),
        ),
      );
      return;
    }
    if (!state.pageThreads) return;
    _panel = state._showing(pageThreads: false, pageShows: const PageList());
  }

  /// [_openPage], as you clicked it: on a Linux that has the app draw no
  /// pages, it opens in your browser too ([openPageElsewhere]; A485), but one
  /// on screen already that went there, whose place opens it again.
  void _clicked(
    PageId page, {
    required PageShows shows,
    required ChatId? pagesOf,
  }) {
    final stood =
        state.open &&
        state.shows == PanelKind.pages &&
        state.agentPage == page &&
        ref.read(pagesThereProvider).contains(page);
    _openPage(page, shows: shows, pagesOf: pagesOf);
    if (!stood && !_isReview(page)) openPageElsewhere(ref.container, page);
  }

  /// A review opens under Code, never as a page (A156).
  void _openPage(
    PageId page, {
    required PageShows shows,
    required ChatId? pagesOf,
  }) {
    if (_isReview(page)) return openReview(page, shows: shows);
    _panel = state._opening(page, shows: shows, pagesOf: pagesOf);
  }

  /// Shows what [kind] holds, while it has something.
  void choose(PanelKind kind) =>
      ref.opening(() => _panel = state._showing(kind: kind));

  /// Closes the panel, docked again for the next one it shows.
  void close() {
    _closeReviewCard();
    _panel = const SidePanel();
  }

  /// Holds [chat]'s review under Code while the server opens it (A132,
  /// A156): its agent's face where it will stand, given the window when
  /// [expand] as it will open, over what Code held ([CodeHeld.reviewing]).
  /// In a chat's panel, its ‹ will go back to the chat's work. Gives back
  /// the opening's read, keyed by the panel it was asked in, which a new
  /// one supersedes and closing ends: only the latest of a panel's lands
  /// ([reviewLands]).
  KeyedRead<Object?> reviewOnItsWay(ChatId? chat, {bool expand = false}) {
    final held = state.code;
    final of = _codeOf(state, chat);
    ref.opening(
      () => _panel = state._showing(
        kind: PanelKind.code,
        expanded: expand || state.expanded,
        code: CodeHeld(
          of: of,
          shows: of == held.of ? held.shows : CodeShows.work,
          review: of == held.of ? held.review : null,
          reviewShows: held.reviewShows,
          reviewGoes: held.reviewGoes,
          reviewThreads: held.reviewThreads,
          reviewing: ReviewAsked(chat),
        ),
      ),
    );
    return ref
        .read(sidePanelsProvider.notifier)
        ._reviews
        .begin(ref.read(panelOwnerProvider));
  }

  /// Lands [asked], the opening of a review, as the server answers it, in
  /// the panel it was asked in, shown or not, never the one showing: [page],
  /// the review it opened, under Code in its place, the panel as wide as it
  /// is now; or, with none, as the server refused it or failed, what Code
  /// held showing again, or the panel closing on nothing. False, touching
  /// nothing, once the opening ended: its panel closed, another review in
  /// its place, or a Back that left it.
  bool reviewLands(KeyedRead<Object?> asked, {PageId? page}) {
    if (!asked.lands) return false;
    asked.end();
    final shown = ref.read(sidePanelsProvider)[asked.key] ?? const SidePanel();
    final landed = switch (page) {
      final page? => shown._showing(
        code: shown.code._reviewing(
          page,
          of: shown.code.of,
          shows: const PageList(),
        ),
      ),
      null => shown._showing(code: shown.code._with(reviewing: null)),
    };
    ref
        .read(sidePanelsProvider.notifier)
        ._put(asked.key, landed.open ? landed : const SidePanel());
    return true;
  }

  /// Leaves the review on its way, ending its request: what Code held
  /// under it shows again, or the panel closes on nothing.
  void _leaveReview() {
    final without = state._showing(code: state.code._with(reviewing: null));
    _panel = without.open ? without : const SidePanel();
  }

  /// Gives the panel the whole window; a chat's Code gives what it shows
  /// the window in the project's Code instead ([_codeGivenWindow]).
  void expand() {
    if (!state.open) return;
    if (state.shows == PanelKind.code &&
        ref.read(panelOwnerProvider) is ChatId &&
        _codeGivenWindow()) {
      return;
    }
    _panel = state._showing(expanded: true);
  }

  /// Docks the panel beside the chat again. A review a chat's Code door
  /// gave the window in the project's Code ([CodeHeld.from]) goes back into
  /// that door, docked beside the chat, as it stands, the project's Code's
  /// panel closing (A156; review.md, *Round 4*, rule 2: "collapse brings it
  /// back beside the chat").
  void collapse() {
    final held = state.code;
    if (held.from case final chat? when state.shows == PanelKind.code) {
      final review = held.review;
      _panel = const SidePanel();
      ref.read(openChatIdProvider.notifier).open(chat);
      if (review == null) return;
      final Object? owner = chat;
      final door = ref.read(sidePanelsProvider)[owner] ?? const SidePanel();
      _panel = door._showing(
        kind: PanelKind.code,
        expanded: false,
        code: CodeHeld(
          of: chat,
          shows: door.code.shows,
          review: review,
          reviewShows: held.reviewShows,
          reviewGoes: held.reviewGoes,
          reviewThreads: held.reviewThreads,
        ),
      );
      return;
    }
    _panel = state._showing(expanded: false);
  }

  /// What a ‹ or Escape that would take away what the panel shows does:
  /// expanded, it first brings the panel back to its width, keeping what it
  /// shows, as Collapse does; at its width, [go] (shell.md, *Expand the
  /// panel*; L167; the owner, 2026-11-19: "the back button should first
  /// return to non-expanded mode"). A step inside what it shows calls none.
  void collapseOr(VoidCallback go) {
    if (state.open && state.expanded) return collapse();
    go();
  }

  /// Opens the expanded decision's thread column, or closes it.
  void toggleThread() => _panel = state._showing(thread: !state.thread);

  /// Shows the decision's history in its place (the decisions page's
  /// history state).
  void history() {
    if (state.decision == null) return;
    ref.opening(() => _panel = state._showing(page: PanelPage.history));
  }

  /// Shows [version] of the decision, from its history, read-only (the
  /// history state, How it behaves 3); its latest is the decision itself.
  void show(int version) {
    final decision = state.decision;
    if (decision == null) return;
    final latest = ref
        .read(decisionsProvider)
        .value
        ?.where((each) => each.id == decision)
        .firstOrNull
        ?.latestVersion;
    ref.opening(
      () => _panel = version == latest
          ? state._showing(page: PanelPage.decision)
          : state._showing(page: PanelPage.version, version: version),
    );
  }

  /// Goes back from a version to the history, and from the history to the
  /// decision.
  void back() => _panel = switch (state.page) {
    PanelPage.version => state._showing(page: PanelPage.history),
    PanelPage.history ||
    PanelPage.decision => state._showing(page: PanelPage.decision),
  };
}

/// How a side panel changes, as each panel's own: what it shows next,
/// what goes from it, and where its page opens.
extension _Changes on SidePanel {
  /// It, [owner]'s, its page, a review of [chat]'s, moved to Code with
  /// what showed beside it: a review is never a page (A156). Its ‹ goes
  /// back to [owner]'s work in a chat's panel, to Code's Work in a
  /// project's Code's, else to [chat]'s work.
  SidePanel _reviewToCode(Object? owner, ChatId chat) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    kind: kind == PanelKind.pages ? PanelKind.code : kind,
    pageGoes: pageGoes,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: CodeHeld(
      of: owner is ChatId
          ? owner
          : pagesBackToView(owner)
          ? null
          : chat,
      shows: code.shows,
      review: agentPage,
      reviewShows: pageShows,
      reviewGoes: pageGoes,
      reviewThreads: pageThreads,
    ),
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It showing [page] under Pages, at what [shows] names, going back to
  /// [pagesOf]'s list, in place of the page or the list Pages held, a
  /// review on its way among it: on screen, at the head's left, the sites
  /// beside it as they were (live.md, *Round 2*).
  SidePanel _opening(
    PageId page, {
    required PageShows shows,
    required ChatId? pagesOf,
  }) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: this.page,
    version: version,
    agentPage: page,
    kind: PanelKind.pages,
    pageShows: shows,
    pageGoes: pageGoes + 1,
    pageThreads: shows is! PageList,
    pagesOf: pagesOf,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It under Pages showing the site at [url] from [from], its tab beside
  /// the page of Ruddr's it holds; with no [url], that page.
  SidePanel _showingSite(Uri? url, {required ChatId? from}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: PanelKind.pages,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    spot: spot,
    webPage: url,
    webFrom: from,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It without the page of Ruddr's it held, the site at [url] from
  /// [from] on screen, and what Pages listed it from kept for its last
  /// site to go back to.
  SidePanel _withoutHeldPage(Uri url, {required ChatId? from}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    kind: PanelKind.pages,
    pageGoes: pageGoes,
    pagesOf: pagesOf,
    webPage: url,
    webFrom: from,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It showing chat [chat]'s threads as [shows] says, the one you were in
  /// left open as you open another ([threadsOpen]), the rest as it was.
  SidePanel _threading(ChatId chat, ThreadShows shows) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: PanelKind.threads,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: chat,
    threadShows: shows,
    threadsOpen: _leftOpen(chat, shows),
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// Which of chat [chat]'s threads stand open beside what [shows] names, as
  /// it takes [threadShows]' place: those that did, and the one you were in
  /// as you open another. A new thread's card from a message folds them all,
  /// and so does coming to Threads.
  Set<ChatThreadId> _leftOpen(ChatId chat, ThreadShows shows) {
    if (threadsShown != chat || shows is ThreadReply) return const {};
    final opens = switch (shows) {
      ThreadFocus(:final thread) => thread,
      _ => null,
    };
    return {
      ...threadsOpen,
      if (opens != null)
        if (threadShows case ThreadFocus(:final thread)) thread,
    }..remove(opens);
  }

  /// It as it shows now, with what's given in its place: a page other than
  /// a version forgets the version, and its page forgets where it was
  /// handed over to open.
  SidePanel _showing({
    bool? expanded,
    bool? thread,
    PanelPage? page,
    int? version,
    PanelKind? kind,
    PageShows? pageShows,
    bool? pageThreads,
    Uri? webPage,
    Set<ChatThreadId>? threadsOpen,
    CodeHeld? code,
  }) {
    final shown = page ?? this.page;
    return SidePanel(
      decision: decision,
      expanded: expanded ?? this.expanded,
      thread: thread ?? this.thread,
      seenAtOpen: seenAtOpen,
      page: shown,
      version: shown == PanelPage.version ? version ?? this.version : null,
      agentPage: agentPage,
      kind: kind ?? this.kind,
      pageShows: pageShows ?? this.pageShows,
      pageGoes: pageGoes,
      pageThreads: pageThreads ?? this.pageThreads,
      pagesOf: pagesOf,
      webPage: webPage ?? this.webPage,
      webFrom: webFrom,
      decisionsOf: decisionsOf,
      threadsOf: threadsOf,
      threadShows: threadShows,
      threadsOpen:
          threadsOpen ??
          (kind == null || kind == this.kind ? this.threadsOpen : const {}),
      code: code ?? this.code,
      terminalsOf: terminalsOf,
      routines: routines,
    );
  }

  /// It showing chat [chat]'s terminals under Terminals, docked beside the
  /// chat, the rest as it was.
  SidePanel _terminals(ChatId chat) => SidePanel(
    decision: decision,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: PanelKind.terminals,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: chat,
    routines: routines,
  );

  /// It showing chat [chat]'s routines under Routines, the one named [name]
  /// opened when given, docked beside the chat, or as wide as it is when
  /// [stays], the rest as it was.
  SidePanel _routining(ChatId chat, String? name, {bool stays = false}) =>
      _holdingRoutines(
        (of: chat, name: name),
        kind: PanelKind.routines,
        expanded: stays && expanded,
      );

  /// It without its chat's routines, the rest as it was.
  SidePanel _withoutRoutines() =>
      _holdingRoutines(null, kind: kind, expanded: expanded);

  SidePanel _holdingRoutines(
    ({ChatId of, String? name})? routines, {
    required PanelKind kind,
    required bool expanded,
  }) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: kind,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    spot: spot,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It without its chat's terminals, the rest as it was.
  SidePanel _withoutTerminals() => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: kind,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    spot: spot,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    routines: routines,
  );

  /// It listing [chat]'s pages under Pages, in place of the page it held,
  /// given the window when [expanded].
  SidePanel _listing(ChatId chat, {required bool expanded}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    kind: PanelKind.pages,
    pageGoes: pageGoes,
    pagesOf: chat,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It listing [chat]'s decisions under Decisions, in place of the
  /// decision it held, what Pages holds kept, [kind]'s showing.
  SidePanel _listingDecisions(
    ChatId chat, {
    PanelKind kind = PanelKind.decisions,
  }) => SidePanel(
    expanded: expanded,
    agentPage: agentPage,
    kind: kind,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: chat,
    threadsOf: threadsOf,
    threadShows: threadShows,
    code: code,
    terminalsOf: terminalsOf,
    routines: routines,
  );

  /// It without its page, which has gone, as [owner]'s: the site on screen
  /// beside it, else the chat's list it
  /// goes back to in its place ([pagesBackOf]), the one it was picked from
  /// or, in a chat's panel, that chat's however it opened (L62), else its
  /// decision or the chat's decisions, else nothing.
  SidePanel _withoutPage(Object? owner) {
    // The site on screen beside it stays.
    if (webPage case final url?) return _withoutHeldPage(url, from: webFrom);
    if (pagesBackOf(this, owner) case final chat?) {
      return _listing(chat, expanded: expanded);
    }
    if (held.every((kind) => kind == PanelKind.pages)) {
      return const SidePanel();
    }
    return SidePanel(
      decision: decision,
      expanded: expanded,
      thread: thread,
      seenAtOpen: seenAtOpen,
      page: page,
      version: version,
      kind: hasDecisions
          ? PanelKind.decisions
          : hasThreads
          ? PanelKind.threads
          : hasCode
          ? PanelKind.code
          : hasTerminals
          ? PanelKind.terminals
          : PanelKind.routines,
      pageGoes: pageGoes,
      decisionsOf: decisionsOf,
      threadsOf: threadsOf,
      threadShows: threadShows,
      code: code,
      terminalsOf: terminalsOf,
      routines: routines,
    );
  }

  /// It without its review, which has gone: the work of the chat it was
  /// opened from in its place, or nothing under Code.
  SidePanel _withoutReview() => _showing(
    code: switch (code.of) {
      final chat? => code._working(chat),
      null => const CodeHeld(),
    },
  );

  /// It without its decision, which has gone and was opened [from]: the
  /// chat's decisions it was picked from, in its place, else its page, a web
  /// page or the chat's pages, else nothing.
  SidePanel _withoutDecision(Place from) {
    if (from case DecisionsPlace(:final chat)) {
      return _listingDecisions(chat, kind: kind);
    }
    if (held.every((kind) => kind == PanelKind.decisions)) {
      return const SidePanel();
    }
    return SidePanel(
      expanded: expanded,
      agentPage: agentPage,
      kind: hasPages
          ? PanelKind.pages
          : hasThreads
          ? PanelKind.threads
          : hasCode
          ? PanelKind.code
          : hasTerminals
          ? PanelKind.terminals
          : PanelKind.routines,
      pageShows: pageShows,
      pageGoes: pageGoes,
      pageThreads: pageThreads,
      pagesOf: pagesOf,
      webPage: webPage,
      webFrom: webFrom,
      threadsOf: threadsOf,
      threadShows: threadShows,
      code: code,
      terminalsOf: terminalsOf,
      routines: routines,
    );
  }
}

/// What you're about to give a decision from its field (the decisions
/// page's `.dbar`; decisions-app.md, A37's answers): the options you
/// picked, your words and what a note pins to; its box says why the last
/// didn't go ([ComposerDrafts.notSent]).
@immutable
class DecisionField {
  const DecisionField({
    this.picked = const [],
    this.repicked = false,
    this.words = '',
    this.pin = 'q',
  });

  /// The options picked, by id, in the order you picked them.
  final List<String> picked;

  /// Whether you picked since the field last gave: until you do, your
  /// answer that waits for Send notes shows as its options' picks
  /// ([picksOf], L218).
  final bool repicked;

  /// What you wrote, as you wrote it.
  final String words;

  /// What a note pins to: `q` for the question, an option's id, or a
  /// capture's name.
  final String pin;

  DecisionField copyWith({
    List<String>? picked,
    bool? repicked,
    String? words,
    String? pin,
  }) => DecisionField(
    picked: picked ?? this.picked,
    repicked: repicked ?? this.repicked,
    words: words ?? this.words,
    pin: pin ?? this.pin,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionField &&
      listEquals(other.picked, picked) &&
      other.repicked == repicked &&
      other.words == words &&
      other.pin == pin;

  @override
  int get hashCode => Object.hash(Object.hashAll(picked), repicked, words, pin);
}

/// The options [decision]'s options show picked, by id: none while your
/// answer is on its way, [going], as the field clears for it (L197); else
/// those you [picked] in its field once you [repicked]; else your answer
/// that waits for Send notes, until you pick again (S136, L218), read from
/// the decision, as its thread and its page's card read it; else what you
/// picked.
List<String> picksOf(
  Decision decision, {
  required List<String> picked,
  required bool repicked,
  DecisionGiving? going,
}) => switch (going) {
  DecisionGiving(note: false) => const [],
  _ when repicked => picked,
  _ => decision.waitingPicks ?? picked,
};

/// What decision [id]'s message box is known by, which keeps the images
/// waiting in it to go with what its field gives (S192).
KeptBox decisionDraft(DecisionId id) => PlaceBox(DraftPlace.decision(id));

/// What you're about to give decision [id], which each decision keeps, its
/// panel closed or showing another too: its words are its box's
/// ([decisionDraft]), and its picks and its pin what the box keeps beside
/// them (A533).
final decisionFieldProvider =
    NotifierProvider.family<DecisionFieldNotifier, DecisionField, DecisionId>(
      DecisionFieldNotifier.new,
    );

/// The decisions whose answer is on its way to the server, each with what
/// it gives: from the frame you press Done or Answer until the server takes
/// it or refuses it (the owner, 2026-11-21: "Clicking "Done" on a decision
/// is still not immediate, which invites clicking again"; L197). Their
/// buttons read as taken meanwhile, and take no other press. Each is an
/// act of yours on its way ([actsProvider]; A425), which answers the
/// decision in the frame you give it ([answering]).
final answersGoingProvider = Provider<Map<DecisionId, DecisionGiving>>(
  (ref) => {
    for (final act in ref.watch(actsProvider))
      if (!act.answered && act.what is DecisionGiving)
        for (final touch in act.touches)
          if (identical(touch.on, decisionActs))
            touch.key as DecisionId: act.what! as DecisionGiving,
  },
);

/// Whether your answer to decision [id] shows as on its way: it has been
/// past [Acts.wait] with no answer from the server (A425's answer 2), or it
/// waited for the server, which doesn't have it (L607), until the server
/// answers it, though it's reached again (A568). Everywhere that says who
/// has the answer reads it here.
final answerLateProvider = Provider.family<bool, DecisionId>(
  (ref, id) =>
      ref.watch(actsProvider.select((acts) => lateIn(acts, decisionActs, id))),
);

/// [decision], at [view], as your answer of [options] makes it, in the
/// frame you give it, as the server will once it takes it (S76): open, it
/// waits on its agent with your answer, which its options' titles name;
/// one that waits [withNotes] for Send notes waits on no one, with it
/// (S136). Its card folds, its counts fall and its panel passes on at once
/// ([decisionsProvider]). The server's row brings it once it holds your
/// answer, or once the decision is no longer open, as its agent settled it
/// meanwhile, whose word stands.
Touch<Decision> answering(
  Decision decision,
  DecisionView view,
  List<String> options, {
  required bool withNotes,
  ActsOn<Decision> on = decisionActs,
}) {
  final titles = {
    for (final option in view.options) option.id: option.title ?? '',
  };
  final answered = List<TitledOption>.unmodifiable([
    for (final option in options) TitledOption(option, titles[option] ?? ''),
  ]);
  return Touch(
    on,
    decision.id,
    makes: (held) => !held.open
        ? held
        : held.copyWith(
            waitsOn: () => withNotes ? null : WaitsOn.agent,
            waitsSince: () => null,
            answered: () => answered,
          ),
    shows: (held) =>
        !held.open ||
        (held.answered != null &&
            listEquals([
              for (final option in held.answered!) option.id,
            ], options)),
  );
}

class DecisionFieldNotifier extends Notifier<DecisionField> {
  /// An answer read for its page's notes ([withPageNotes]) before it goes:
  /// another meanwhile, from the card or the panel, sends nothing.
  bool _answering = false;

  /// Your latest answer's way to the server, whatever it comes to: a note
  /// you give while it's on its way goes after it (A426).
  Future<void> _answered = Future<void>.value();

  /// Your answer of [options] to [decision] at [view], as it touches the
  /// decisions' list and, where its chat's model holds it, the chat's card
  /// ([answering]): it stands in each until each tells it.
  List<Touch<Decision>> _answeringIn(
    Decision decision,
    DecisionView view,
    List<String> options, {
    required bool withNotes,
  }) => [
    answering(decision, view, options, withNotes: withNotes),
    if (ref
            .read(chatModelsProvider)[decision.chat]
            ?.decisions
            .containsKey(decision.id) ??
        false)
      answering(
        decision,
        view,
        options,
        withNotes: withNotes,
        on: chatDecisionActs,
      ),
  ];

  DecisionFieldNotifier(this.id);

  final DecisionId id;

  /// Whether the field asks for the keys the next time it shows, as a
  /// check's card's Note asks it to.
  var _keysAsked = false;

  /// What its box keeps beside its words: the options you picked and what a
  /// note pins to.
  static const _picks = 'picks', _pin = 'pin';

  @override
  DecisionField build() {
    final box = decisionDraft(id);
    ref
      ..onDispose(HeldHere.join(_holds))
      ..listen(
        composerDraftsProvider.select((all) => all[box] ?? ''),
        (_, words) => state = state.copyWith(words: words),
      )
      ..listen(
        boxBesideProvider.select((all) => all[box]),
        (_, beside) => state = _beside(state, beside),
      );
    return _beside(
      DecisionField(words: ref.read(composerDraftsProvider)[box] ?? ''),
      ref.read(boxBesideProvider)[box],
    );
  }

  /// Whether it holds picks that only this window has, for a decision that
  /// still waits for them: its box keeps them beside what you write in it,
  /// and with nothing there, keeps none ([BoxDraft.holds]).
  bool _holds() =>
      state.picked.isNotEmpty &&
      !ref.read(draftSyncProvider).holds(decisionDraft(id)).holds &&
      (ref.read(decisionsProvider).value ?? const <Decision>[]).any(
        (decision) => decision.id == id && decision.open && !decision.locked,
      );

  /// [field] with the picks and the pin its box keeps, [beside].
  static DecisionField _beside(
    DecisionField field,
    Map<String, Object?>? beside,
  ) => field.copyWith(
    picked: switch (beside?[_picks]) {
      final List<Object?> picks => [...picks.whereType<String>()],
      _ => const [],
    },
    repicked: beside?.containsKey(_picks) ?? false,
    pin: switch (beside?[_pin]) {
      final String pin => pin,
      _ => 'q',
    },
  );

  /// The field picks [picks], none picked anew where null, and pins to
  /// [pin], in its box beside its words.
  void _keepBeside({required List<String>? picks, required String pin}) {
    ref.read(boxBesideProvider.notifier)
      ..put(decisionDraft(id), _picks, picks)
      ..put(decisionDraft(id), _pin, pin == 'q' ? null : pin);
    state = state.copyWith(
      picked: picks ?? const [],
      repicked: picks != null,
      pin: pin,
    );
  }

  /// The field holds nothing, what it held given.
  void _clear() {
    ref.read(composerDraftsProvider.notifier).sent(decisionDraft(id));
    _keepBeside(picks: null, pin: 'q');
    state = const DecisionField();
  }

  /// Picks [decision]'s [option], or unpicks it, from what its options
  /// show picked ([picksOf]): of several, ticks or unticks it; of one, picks
  /// it in place of another, and a second pick unpicks it, so that the
  /// field can send a note again.
  void pick(Decision decision, String option) {
    final picked = picksOf(
      decision,
      picked: state.picked,
      repicked: state.repicked,
      going: ref.read(answersGoingProvider)[id],
    );
    _keepBeside(
      picks: picked.contains(option)
          ? [
              for (final each in picked)
                if (each != option) each,
            ]
          : decision.kind == DecisionKind.several
          ? [...picked, option]
          : [option],
      pin: state.pin,
    );
    _saysNoMore();
  }

  /// Picks [options] alone, whatever was picked, as the phone's answer
  /// sheet answers with them.
  void pickJust(List<String> options) {
    _keepBeside(picks: options, pin: state.pin);
    _saysNoMore();
  }

  /// Keeps [words] as what you wrote.
  void write(String words) =>
      ref.read(composerDraftsProvider.notifier).write(decisionDraft(id), words);

  /// Pins the next note to [pin].
  void pinTo(String pin) {
    _keepBeside(picks: state.repicked ? state.picked : null, pin: pin);
    _saysNoMore();
  }

  /// Why the last you gave didn't go goes, as you give again, or pick or
  /// pin anew: its box says it otherwise until your words go or you clear
  /// them.
  void _saysNoMore() =>
      ref.read(composerNotSentProvider.notifier).sent(decisionDraft(id));

  /// Asks the field for the keys, now if it shows, else as it next does.
  void askForKeys() {
    _keysAsked = true;
    ref.notifyListeners();
  }

  /// Whether the field was asked for the keys since it last took them, which
  /// it takes now.
  bool takeKeys() {
    final asked = _keysAsked;
    _keysAsked = false;
    return asked;
  }

  /// Gives [decision] at [view], the version you see, what [givingOf] says
  /// the field holds, with the images waiting in its box, each marker its
  /// token (S192): it clears at once, and comes back, its images too,
  /// with the server's reason if it refuses. A note stands on its way in
  /// the thread ([goingProvider]) until the entry it made takes its place;
  /// an answer lost on the way, a note's or an answer's, goes again under
  /// its id until the server answers (A338). An answer to a question of a
  /// page whose notes go together waits with them for Send notes
  /// ([withPageNotes]). An answer while another is on its way sends
  /// nothing, and leaves the field as it is. An answer is an act of yours
  /// ([answering]; A425): from the frame you give it, the decision stands
  /// answered, its card folded and its counts fallen, its buttons read as
  /// taken ([answersGoingProvider]; L197), and [passes] is told its word,
  /// as `A`, `none` or a check's `Done` or `Approve`, for the panel to pass
  /// on. One the server refuses stands again as it was, and says why
  /// ([_refused]). Answers that word once the server takes it; null for a
  /// note, or for what didn't go.
  Future<String?> give(
    Decision decision,
    DecisionView view, {
    bool done = false,
    void Function(String answer)? passes,
  }) async {
    final giving = givingOf(state, decision, view, done: done);
    // The server takes one answer at a time: another while one is on its
    // way sends nothing, as the server would refuse it once it took the
    // first.
    if (giving == null ||
        (!giving.note &&
            (_answering || ref.read(answersGoingProvider).containsKey(id)))) {
      return null;
    }
    final given = state;
    final from = ref.read(draftSyncProvider).sending(decisionDraft(id));
    final boxImages = ref.read(composerImagesProvider.notifier);
    final (:text, :images) = boxImages.take(decisionDraft(id), giving.words);
    _clear();
    _saysNoMore();
    // Trimmed as every note is, a picture's space kept (A343), with what
    // you picked in it that its agent takes (S757).
    final kept = trimmedWithChips(
      text,
      ref.read(mentionMarksProvider).chipsIn(text),
    );
    final picks = ref
        .read(givenPicksProvider)
        .takenIn(decision.chat, kept.chips);
    final backend = ref.read(backendProvider);
    // What didn't go comes back with its images, each where its token
    // stood.
    DecisionField back() => images.isEmpty
        ? given
        : given.copyWith(
            words: boxImages.placeBack(decisionDraft(id), text, images),
          );
    var went = false;
    var marked = false;
    try {
      if (giving.note) {
        final after = _answered;
        await ref
            .read(goingProvider.notifier)
            .send(
              decisionDraft(id),
              (sendId) async {
                await after;
                final chips = await picks;
                return from(
                  (box) => backend.noteDecision(
                    id,
                    version: view.version,
                    pin: giving.pin,
                    text: kept.text,
                    images: images,
                    chips: chips,
                    sendId: sendId,
                    box: box,
                  ),
                );
              },
              landed: (sendId, {made}) =>
                  decisionEntrySent(id, sendId, made: made),
              words: kept.text,
              images: images,
              chips: picks is List<MessageChip> ? picks : kept.chips,
              pin: giving.pin,
            );
        return null;
      }
      _answering = marked = true;
      final withNotes = await withPageNotes(decision);
      final word = switch (giving) {
        _ when decision.kind == DecisionKind.check => decision.checkAnswer.word,
        DecisionGiving(options: []) => 'none',
        DecisionGiving(:final options) => options.join(', '),
      };
      final going = ref
          .read(actsProvider.notifier)
          .actThatWaits(
            _answeringIn(decision, view, giving.options, withNotes: withNotes),
            (waits) => _sends(
              (sendId) async {
                final chips = await picks;
                return from(
                  (box) => backend.answerDecision(
                    id,
                    version: view.version,
                    options: giving.options,
                    note: kept.text.isEmpty ? null : kept.text,
                    images: images,
                    chips: chips,
                    withNotes: withNotes,
                    sendId: sendId,
                    box: box,
                  ),
                );
              },
              options: giving.options,
              words: kept.text,
              chips: picks is List<MessageChip> ? picks : kept.chips,
              images: images,
              waits: waits,
            ),
            what: giving,
          );
      _answered = going.then<void>((_) {}, onError: (Object _) {});
      _answering = false;
      went = true;
      passes?.call(word);
      await going;
      return word;
    } on Refused catch (refused) {
      if (ref.mounted) _refused(decision, back(), refused.reason);
    } catch (error, stack) {
      // What failed before it went, as the window's list of pages that
      // tells whether it waits with them: nothing went. One that went and
      // lost its answer stays on its way, saying so past its wait (A425's
      // answer 2).
      if (ref.mounted && !went) {
        _refused(decision, back(), "the server didn't take it");
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while giving a decision your words'),
        ),
      );
    } finally {
      if (marked) _answering = false;
    }
    return null;
  }

  /// Sends your answer of [options], with your [words] and [images], through
  /// [call]: on its way in the decision's thread, as a note is
  /// ([goingProvider]), until the entry it made takes its place or the
  /// server refuses it (A568). [waits] is told as it waits for the server.
  Future<DecisionEntry> _sends(
    Future<DecisionEntry> Function(String sendId) call, {
    required List<String> options,
    required void Function() waits,
    String words = '',
    List<MessageChip> chips = const [],
    List<YourImage> images = const [],
  }) => ref
      .read(goingProvider.notifier)
      .send(
        decisionDraft(id),
        call,
        landed: (sendId, {made}) => decisionEntrySent(id, sendId, made: made),
        options: options,
        words: words,
        chips: chips,
        images: images,
        waits: waits,
      );

  /// Gives [check] its one answer, Done or Approve, at [view], the version
  /// you see, with no note, whatever the field holds, as its card's button
  /// does, unless another answer to it is on its way; on a page whose
  /// notes go together, it waits with them ([withPageNotes]). It's an act
  /// of yours, as an answer is ([give]): answered in the frame you give it,
  /// [passes] told its word then, an answer lost on the way sent again
  /// under its id until the server answers (A338). Answers its word, as
  /// `Done`, once the server takes it; null for what didn't go: one the
  /// server refuses, as one settled meanwhile, stands again as the check
  /// stood, and says why under its field and on its card.
  Future<String?> done(
    Decision check,
    DecisionView view, {
    void Function(String answer)? passes,
  }) async {
    if (_answering || ref.read(answersGoingProvider).containsKey(id)) {
      return null;
    }
    _saysNoMore();
    final backend = ref.read(backendProvider);
    final word = check.checkAnswer.word;
    var went = false;
    _answering = true;
    try {
      final withNotes = await withPageNotes(check);
      final going = ref
          .read(actsProvider.notifier)
          .actThatWaits(
            _answeringIn(check, view, const [], withNotes: withNotes),
            (waits) => _sends(
              (sendId) => backend.answerDecision(
                id,
                version: view.version,
                options: const [],
                withNotes: withNotes,
                sendId: sendId,
              ),
              options: const [],
              waits: waits,
            ),
            what: const DecisionGiving.answer([], ''),
          );
      _answered = going.then<void>((_) {}, onError: (Object _) {});
      _answering = false;
      went = true;
      passes?.call(word);
      await going;
      return word;
    } on Refused catch (refused) {
      if (ref.mounted) _refused(check, null, refused.reason);
      return null;
    } catch (error, stack) {
      // What failed before it went, as the window's list of pages that
      // tells whether it waits with them: nothing went. One that went and
      // lost its answer stays on its way, saying so past its wait.
      if (ref.mounted && !went) {
        _refused(check, null, "the server didn't take it");
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while answering a check'),
        ),
      );
      return null;
    } finally {
      _answering = false;
    }
  }

  /// The server refused your answer to [decision], for [reason]: it stands
  /// again as it was, its card back in its chat and its counts with it,
  /// your words in its field as [given] held them, or, for a check's one
  /// answer, as the field holds them now, why under it; a panel that passed
  /// on from it stays where you are, its band saying it wasn't answered and
  /// why (A425's answer 1).
  void _refused(Decision decision, DecisionField? given, String reason) {
    if (given != null) _giveBack(given);
    ref
        .read(composerDraftsProvider.notifier)
        .notSent(decisionDraft(decision.id), reason);
    ref.read(passedOnProvider.notifier).refused(decision.id, reason);
  }

  /// Whether an answer to [decision] waits with its page's notes for Send
  /// notes (S136; decisions.md, *An answer waits with them*): it is a
  /// question of a page whose notes go together, as the window has the
  /// page now, or, before the window's list of pages first comes, once it
  /// comes: until then, the answer can't tell, and waits too. At once, or on
  /// no page, it goes as it's given.
  Future<bool> withPageNotes(Decision decision) async {
    if (!decision.onPage) return false;
    final List<AgentPage> pages;
    if (ref.read(agentPagesProvider).value case final had?) {
      pages = had;
    } else {
      pages = await ref.read(agentPagesProvider.future);
    }
    return answersWithNotes(pages, decision);
  }

  /// Puts back [given], what didn't go: its words ahead of what you wrote
  /// since, with a blank line between, and its pick and pin unless you made
  /// others since.
  void _giveBack(DecisionField given) {
    final since = state;
    final kept = since.picked.isEmpty ? given : since;
    _keepBeside(
      picks: kept.repicked ? kept.picked : null,
      pin: since.pin == 'q' ? given.pin : since.pin,
    );
    write(
      since.words.isEmpty ? given.words : '${given.words}\n\n${since.words}',
    );
  }
}

/// What [field] gives [decision] at [view]: an answer of what you picked,
/// your words going with it, or with none picked a note of your words
/// alone; and [done], its answer with nothing picked, a check's Done or
/// Approve, or, of several, none of them, your words as its note. Null when
/// there's nothing to give.
DecisionGiving? givingOf(
  DecisionField field,
  Decision decision,
  DecisionView view, {
  bool done = false,
}) {
  // Its words as written: they're trimmed as they go, once their pictures
  // are tokens, as every note is ([DecisionFieldNotifier.give]; A343).
  final words = field.words;
  final note = words.trim().isEmpty
      ? null
      : DecisionGiving.note(field.pin, words);
  // In the decision's order, however they were picked.
  final picked = [
    for (final option in view.options)
      if (field.picked.contains(option.id)) option.id,
  ];
  // Your answer with its agent takes no other until it replies: only notes
  // go (design page 2's round 2); and a closed one takes a note alone,
  // which reopens it (A383).
  if (decision.locked || !decision.open) return note;
  return switch (decision.kind) {
    DecisionKind.one || DecisionKind.several when picked.isNotEmpty =>
      DecisionGiving.answer(picked, words),
    DecisionKind.check ||
    DecisionKind.several when done => DecisionGiving.answer(const [], words),
    _ => note,
  };
}

/// What a decision's field gives: a note on [pin], or an answer of
/// [options], with [words], as written, which may be none for an answer.
@immutable
class DecisionGiving {
  const DecisionGiving.note(this.pin, this.words)
    : note = true,
      options = const [];

  const DecisionGiving.answer(this.options, this.words)
    : note = false,
      pin = 'q';

  final bool note;
  final String pin;
  final List<String> options;
  final String words;
}

/// The bytes of a capture: of decision [key].$1, by its name, [key].$2, at
/// the reading of its view's captures [key].$3
/// ([DecisionView.capturesReading]).
final captureBytesProvider = FutureProvider.autoDispose
    .family<Uint8List, (DecisionId, String, (int, int))>(
      (ref, key) => ref.watch(backendProvider).capture(key.$1, key.$2),
      retry: (_, _) => null,
    );

/// The parts of a decision's captures that the capture bar switches
/// (decisions.md, *Captures*), each in the bar's order: the states in their
/// names' order, the widths widest first, and the themes light, then dark,
/// then any other in its name's order.
@immutable
class CaptureParts {
  const CaptureParts({
    required this.states,
    required this.widths,
    required this.themes,
  });

  /// The parts of [captures].
  factory CaptureParts.of(Iterable<Capture> captures) {
    int themeOrder(String a, String b) {
      int rank(String theme) => switch (theme) {
        'light' => 0,
        'dark' => 1,
        _ => 2,
      };
      final ranked = rank(a).compareTo(rank(b));
      return ranked != 0 ? ranked : a.compareTo(b);
    }

    return CaptureParts(
      states: {for (final capture in captures) capture.state}.toList()..sort(),
      widths: {for (final capture in captures) capture.width}.toList()
        ..sort((a, b) => b.compareTo(a)),
      themes: {for (final capture in captures) capture.theme}.toList()
        ..sort(themeOrder),
    );
  }

  final List<String> states;
  final List<int> widths;
  final List<String> themes;

  /// Whether there's nothing to switch: no captures.
  bool get isEmpty => states.isEmpty;

  /// What the bar shows of [choice]: each part as chosen while the captures
  /// have it, else the first state, the widest width, and the theme of
  /// [brightness], the app's, when the captures have it.
  CaptureShown shownOf(CaptureChoice choice, Brightness brightness) {
    final theme = switch (brightness) {
      Brightness.light => 'light',
      Brightness.dark => 'dark',
    };
    return CaptureShown(
      state: states.contains(choice.state) ? choice.state! : states.first,
      width: widths.contains(choice.width) ? choice.width! : widths.first,
      theme: themes.contains(choice.theme)
          ? choice.theme!
          : themes.contains(theme)
          ? theme
          : themes.first,
    );
  }
}

/// What the capture bar shows: a state, a width and a theme.
@immutable
class CaptureShown {
  const CaptureShown({
    required this.state,
    required this.width,
    required this.theme,
  });

  final String state;
  final int width;
  final String theme;

  /// The name of [option]'s capture at it, whether the agent made it or
  /// not.
  String nameOf(String option) =>
      '${option.toLowerCase()}.$state.$width.$theme.png';
}

/// What you chose on a decision's capture bar, part by part; a part you
/// didn't choose shows as [CaptureParts.shownOf] starts it.
@immutable
class CaptureChoice {
  const CaptureChoice({this.state, this.width, this.theme});

  final String? state;
  final int? width;
  final String? theme;

  @override
  bool operator ==(Object other) =>
      other is CaptureChoice &&
      other.state == state &&
      other.width == width &&
      other.theme == theme;

  @override
  int get hashCode => Object.hash(state, width, theme);
}

/// What you chose on decision [id]'s capture bar, while it shows, docked or
/// expanded alike.
final captureChoiceProvider = NotifierProvider.autoDispose
    .family<CaptureChoiceNotifier, CaptureChoice, DecisionId>(
      CaptureChoiceNotifier.new,
    );

class CaptureChoiceNotifier extends Notifier<CaptureChoice> {
  CaptureChoiceNotifier(this.id);

  final DecisionId id;

  @override
  CaptureChoice build() => const CaptureChoice();

  void chooseState(String chosen) => state = CaptureChoice(
    state: chosen,
    width: state.width,
    theme: state.theme,
  );

  void chooseWidth(int chosen) => state = CaptureChoice(
    state: state.state,
    width: chosen,
    theme: state.theme,
  );

  void chooseTheme(String chosen) => state = CaptureChoice(
    state: state.state,
    width: state.width,
    theme: chosen,
  );
}

/// What the Decisions view lists of a project's decisions (the decisions
/// page's view state, How it behaves 2): all of them, the open ones, the
/// settled ones or the built ones.
enum DecisionsTab { all, open, settled, built }

/// What a project's Decisions view shows (the decisions page's view and
/// find states; decisions-app.md, A38's answers 6 to 8): its tab, what Find
/// looks for and where, and the topics of Settled you opened, closed or
/// showed whole. No chip narrows it to a topic (decisions/p4 A, L164): Find
/// finds one by its name.
@immutable
class DecisionsShown {
  const DecisionsShown({
    this.tab = DecisionsTab.all,
    this.find = '',
    this.everywhere = false,
    this.opened = const {},
    this.whole = const {},
  });

  final DecisionsTab tab;

  /// What Find looks for, as you typed it; empty while it doesn't look.
  final String find;

  /// Whether Find looks in every project, not only the view's.
  final bool everywhere;

  /// The topics of Settled you opened, each closed until you do (design
  /// page 14, navigation.md's *Every list in three groups*).
  final Set<String> opened;

  /// The topics of Settled that show every row, not only their three
  /// newest.
  final Set<String> whole;

  /// Whether Find looks for anything.
  bool get finding => find.trim().isNotEmpty;

  DecisionsShown copyWith({
    DecisionsTab? tab,
    String? find,
    bool? everywhere,
    Set<String>? opened,
    Set<String>? whole,
  }) => DecisionsShown(
    tab: tab ?? this.tab,
    find: find ?? this.find,
    everywhere: everywhere ?? this.everywhere,
    opened: opened ?? this.opened,
    whole: whole ?? this.whole,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionsShown &&
      other.tab == tab &&
      other.find == find &&
      other.everywhere == everywhere &&
      setEquals(other.opened, opened) &&
      setEquals(other.whole, whole);

  @override
  int get hashCode => Object.hash(
    tab,
    find,
    everywhere,
    Object.hashAllUnordered(opened),
    Object.hashAllUnordered(whole),
  );
}

/// What project [ProjectId]'s Decisions view shows, while it shows.
final decisionsShownProvider = NotifierProvider.autoDispose
    .family<DecisionsShownNotifier, DecisionsShown, ProjectId>(
      (_) => DecisionsShownNotifier(),
    );

/// What chat [ChatId]'s Decisions lists show, while one shows
/// (navigation.md, *One door per kind*): the topics of Settled you opened,
/// closed or showed whole, as in a project's view, which stand as you left
/// them in the chat while the app runs (A344).
final chatDecisionsShownProvider = NotifierProvider.autoDispose
    .family<DecisionsShownNotifier, DecisionsShown, ChatId>(
      DecisionsShownNotifier.ofChat,
    );

/// What a list of decisions shows: a project's Decisions view, or a chat's
/// Decisions.
class DecisionsShownNotifier extends Notifier<DecisionsShown> {
  DecisionsShownNotifier() : chat = null;

  /// Chat [chat]'s Decisions, whose topics stand as you left them in it
  /// ([ListFolds]); its Find starts empty each time it shows.
  DecisionsShownNotifier.ofChat(ChatId this.chat);

  final ChatId? chat;

  /// Where its chat keeps its topics; none for a project's view.
  ListFolds? get _folds => switch (chat) {
    final chat? => ref.read(listSpotsProvider).foldsOf(chat),
    null => null,
  };

  @override
  DecisionsShown build() => switch (_folds) {
    final folds? => DecisionsShown(
      opened: folds.decisionTopics.value,
      whole: folds.wholeTopics.value,
    ),
    null => const DecisionsShown(),
  };

  void choose(DecisionsTab tab) => state = state.copyWith(tab: tab);

  /// Looks for [text] as you type it.
  void look(String text) => state = state.copyWith(find: text);

  /// Looks in every project, or in the view's alone.
  void lookEverywhere(bool everywhere) =>
      state = state.copyWith(everywhere: everywhere);

  /// Opens one of Settled's topics, or closes it.
  void flip(String topic) {
    state = state.copyWith(
      opened: state.opened.contains(topic)
          ? {...state.opened}.difference({topic})
          : {...state.opened, topic},
    );
    _folds?.decisionTopics.value = state.opened;
  }

  /// Shows every row of one of Settled's topics.
  void showWhole(String topic) {
    state = state.copyWith(whole: {...state.whole, topic});
    _folds?.wholeTopics.value = state.whole;
  }
}

/// The decisions Find finds for a text in a project, or in every project
/// with null (decisions-app.md, A38's question on S46), or, given a chat,
/// where its chat's are kept (S355). A find the server refuses fails it.
final foundDecisionsProvider = FutureProvider.autoDispose
    .family<List<DecisionMatch>, (String, ProjectId?, ChatId?)>(
      (ref, key) => ref
          .watch(backendProvider)
          .findDecisions(key.$1, project: key.$2, chat: key.$3),
      retry: (_, _) => null,
    );

/// The name the agent of chat [ChatId] goes by in a decision's states (design
/// page 2's round 2, "waits on coordinator"), as its thread names its
/// replies: its name in its team, else its chat's (A67a's question 4).
final agentNameProvider = Provider.family<String, ChatId>((ref, id) {
  final chat = ref
      .watch(chatsProvider)
      .value
      ?.where((each) => each.id == id)
      .firstOrNull;
  return chat == null ? 'its agent' : chat.name;
});

/// Your latest answer in [view]'s thread, as its decision's options and
/// band say it (design page 2's round 2), and its settle's when it settled
/// on it; null with none.
DecisionEntry? latestAnswer(DecisionView view) => view.thread
    .where((entry) => entry.kind == DecisionEntryKind.answer)
    .lastOrNull;

/// What of yours [decision]'s agent replied to last in [view]'s thread,
/// `answer` or `note`, while that reply puts it back on you (design page
/// 2's round 2); null otherwise.
String? repliedTo(Decision decision, DecisionView view) {
  if (!decision.onYou) return null;
  final talk = [
    for (final entry in view.thread)
      if (entry.talk) entry,
  ];
  return switch (talk) {
    [
      ...,
      DecisionEntry(kind: DecisionEntryKind.answer),
      DecisionEntry(kind: DecisionEntryKind.reply),
    ] =>
      'answer',
    [
      ...,
      DecisionEntry(kind: DecisionEntryKind.note),
      DecisionEntry(kind: DecisionEntryKind.reply),
    ] =>
      'note',
    _ => null,
  };
}

/// What [decision] was answered with while it waits on its agent, as its
/// states say it: its options' letters or numbers, as `A` or `1, 3`, none
/// for several answered with none, and a check's answer given, as `Done` or
/// `Approved`; null while it holds no answer.
String? answerOf(Decision decision) => switch (decision.answered) {
  null => null,
  _ when decision.kind == DecisionKind.check => decision.checkAnswer.given,
  [] => 'none',
  final options => [for (final option in options) option.id].join(', '),
};

/// What [decision] says at its card's foot, and its row's in the Decisions
/// view, of whom it waits on (design page 2's round 2), its agent called
/// [agent]: Waits on you, with who replied once its agent [replied] to
/// you; answered, with the answer, as `Answered A · waits on coordinator`
/// or a check's `Done · waits on coordinator` or `Approved · waits on
/// coordinator`, or `Answered A · waits for Send notes` while your answer
/// waits with its page's notes (S136); or, for a note alone, `Waits on
/// coordinator`. Null for one settled, or that goes on without you.
String? waitsWords(
  Decision decision,
  String agent, {
  bool replied = false,
  bool late = false,
}) => switch (decision) {
  // Your answer on its way past its wait, its answer lost (A425's
  // answer 2): it says so, and never reads as taken.
  Decision(answered: _?) when late => switch (answerOf(decision)) {
    final given? when decision.kind == DecisionKind.check =>
      '$given · on its way',
    final answer => 'Answered $answer · on its way',
  },
  Decision(answerWaits: true) => switch (answerOf(decision)) {
    final given? when decision.kind == DecisionKind.check =>
      '$given · waits for Send notes',
    final answer => 'Answered $answer · waits for Send notes',
  },
  Decision(onAgent: true) => switch (answerOf(decision)) {
    final given? when decision.kind == DecisionKind.check =>
      '$given · waits on $agent',
    final answer? => 'Answered $answer · waits on $agent',
    null => 'Waits on $agent',
  },
  Decision(state: DecisionState.waiting) when replied =>
    'Waits on you · $agent replied',
  Decision(state: DecisionState.waiting) => 'Waits on you',
  _ => null,
};

/// What the side panel passed on from as you answered (design page 2's
/// round 2, p2): the decision you [answered], with what, [answer], as `A`;
/// the one it passed [to]; and how many were on you there as it did,
/// [left], where you answered it, a page's questions counted once, or on
/// its page, [onPage]; and whether your answer waits with its page's notes
/// for Send notes, [withNotes] (S136). Its band stands over [to] while it
/// shows. It passes on in the frame you answer (A425): one the server
/// refuses then says why, [refusal], its band saying it wasn't answered.
@immutable
class PassedOn {
  const PassedOn({
    required this.answered,
    required this.answer,
    required this.to,
    required this.left,
    this.onPage = false,
    this.withNotes = false,
    this.refusal,
  });

  /// Why the server refused the answer it passed on from; null while it
  /// didn't.
  final String? refusal;

  final Decision answered;
  final String answer;
  final DecisionId to;
  final int left;
  final bool onPage;
  final bool withNotes;
}

/// The asks to bring a thread's newest reply into sight that wait for a
/// view of it, as a chip of a chat's answers makes them (A236; threads.md,
/// *A reply to your note says where it is*): each by the thread it names
/// ([decisionThread], [noteThread]), with its number. The first view of
/// that thread to stand, or one standing already, takes its view to its
/// foot, as To the latest does, and serves it ([FootAsks.served]): one that
/// opens later opens as it always does. A decision's commits are asked into
/// sight in the same way ([decisionCommits]).
final footAsksProvider = NotifierProvider<FootAsks, Map<Object, int>>(
  FootAsks.new,
);

/// What [footAsksProvider] knows decision [id]'s thread by.
Object decisionThread(DecisionId id) => ('decision', id);

/// What [footAsksProvider] knows decision [id]'s commits by, which Built in in
/// its head asks into sight (A503).
Object decisionCommits(DecisionId id) => ('commits', id);

/// What [footAsksProvider] knows the thread of note [note] of page [page]
/// by, a review's too.
Object noteThread(PageId page, String note) => ('note', page, note);

/// Makes and serves the asks to bring a thread's newest reply into sight
/// ([footAsksProvider]).
class FootAsks extends Notifier<Map<Object, int>> {
  /// How many asks it took, which numbers each.
  var _asked = 0;

  @override
  Map<Object, int> build() => const {};

  /// Asks the views of [thread] to bring its newest reply into sight.
  void ask(Object thread) => state = {...state, thread: ++_asked};

  /// A view of [thread] took its view to its foot for ask [asked]: it waits
  /// no more, unless another came since.
  void served(Object thread, int asked) {
    if (state[thread] != asked) return;
    state = {...state}..remove(thread);
  }
}

/// The ask that waits to bring [thread]'s newest reply into sight
/// ([footAsksProvider]), for a view of it to take as its thread's
/// `toFoot`, and what it tells once it did, which serves it.
({int? toFoot, ValueChanged<int> onToFoot}) footAskOf(
  WidgetRef ref,
  Object thread,
) => (
  toFoot: ref.watch(footAsksProvider.select((asks) => asks[thread])),
  onToFoot: (asked) =>
      ref.read(footAsksProvider.notifier).served(thread, asked),
);

/// What the side panel last passed on from, as you answered ([PassedOn]);
/// null before it did.
final passedOnProvider = NotifierProvider<PassedOnNotifier, PassedOn?>(
  PassedOnNotifier.new,
);

/// Its band goes once the panel, or the phone's screen, shows another than
/// the decision it passed to.
class PassedOnNotifier extends Notifier<PassedOn?> {
  @override
  PassedOn? build() {
    void moved() {
      final passed = state;
      if (passed != null && !_shows(passed.to)) state = null;
    }

    // What the panel shows comes of these, which the panel's own reads of
    // this don't depend on.
    ref.listen(sidePanelsProvider, (_, _) => moved());
    ref.listen(panelOwnerProvider, (_, _) => moved());
    return null;
  }

  @override
  set state(PassedOn? passed) => super.state = passed;

  /// The server refused your answer to [answered], for [reason]: the band
  /// that passed on from it, while it shows, says so, the panel staying
  /// where you are (A425's answer 1).
  void refused(DecisionId answered, String reason) {
    final passed = state;
    if (passed == null || passed.answered.id != answered) return;
    state = PassedOn(
      answered: passed.answered,
      answer: passed.answer,
      to: passed.to,
      left: passed.left,
      onPage: passed.onPage,
      withNotes: passed.withNotes,
      refusal: reason,
    );
  }

  /// Whether the panel shows decision [id], or the phone's screens do, its
  /// history over it too.
  bool _shows(DecisionId id) {
    final panel = ref.read(sidePanelProvider);
    return panel.decisionShown == id &&
            (panel.page == PanelPage.decision ||
                ref.read(phoneFrameProvider).stands) ||
        panel.pageShown != null && panel.pageShows == PageQuestionShows(id);
  }
}

/// What of [decisions] waits on you, the newest first, as Needs you lists
/// it ([_newestFirst]).
List<Decision> waitingOnYou(Iterable<Decision> decisions) => _newestFirst([
  for (final decision in decisions)
    if (decision.needsYou) decision,
]);

/// What of [decisions] is on you, the newest first ([_newestFirst]), as a
/// list's Waiting on you holds it (navigation.md, *Every list in three
/// groups*; L280): what waits on you, and what its agent goes on without
/// meanwhile, Not blocking, among them.
List<Decision> onYouNewestFirst(Iterable<Decision> decisions) => _newestFirst([
  for (final decision in decisions)
    if (decision.onYou) decision,
]);

/// [decisions], the newest first (the owner, 2026-11-30: "Recent ones can
/// be blocking current work"; L280): by when each opened, the later first,
/// one whose time isn't known after those whose is, and of two at once the
/// one the server opened later, by id.
List<Decision> _newestFirst(List<Decision> decisions) =>
    decisions..sort((a, b) {
      final opened = switch ((a.openedAt, b.openedAt)) {
        (final a?, final b?) => b.compareTo(a),
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
      };
      return opened != 0 ? opened : b.id.value.compareTo(a.id.value);
    });

/// Whether [a] opened before [b] (below 0), after it (above 0), or is it:
/// by when each opened, one whose time isn't known after those whose is,
/// and of two at once by id, the order the server opens them in.
int _byOpening(Decision a, Decision b) {
  final opened = switch ((a.openedAt, b.openedAt)) {
    (final a?, final b?) => a.compareTo(b),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
  return opened != 0 ? opened : a.id.value.compareTo(b.id.value);
}

/// Passes on from [answered], which [holder] has open ([OpenDecision]), as
/// you give it [answer]: to the next one on you where you opened it
/// ([placeOf], [nextOnYou]), which [shows] shows there, taking its place in
/// the trail; or, with none left there, [back] to where it was opened from,
/// but only once it [leaves]. On both devices the same (navigation.md, *Your
/// answer passes on where you opened it*). Whether it passed on, or left.
bool passesOn(
  T Function<T>(ProviderListenable<T> provider) read,
  Decision answered,
  String answer, {
  required Object? holder,
  required bool leaves,
  required VoidCallback back,
  required void Function(DecisionId next, Opened how) shows,
}) {
  final how = read(
    trailProvider.notifier,
  ).of((holder: holder, id: answered.id));
  final place = placeOf(read, answered, how);
  final next = nextOnYou(place, answered);
  if (next == null) {
    if (leaves) back();
    return leaves;
  }
  shows(next.id, how.passedOn(answered.id));
  // Once it shows, as the band goes once another does.
  final pages = read(agentPagesProvider).value;
  read(passedOnProvider.notifier).state = PassedOn(
    answered: answered,
    answer: answer,
    to: next.id,
    left: leftOnYou(place, answered, pages),
    withNotes: answersWithNotes(pages ?? const [], answered),
  );
  return true;
}

/// The decisions of the place you opened [answered] from, [opened], which
/// your answer passes on within (navigation.md, *Your answer passes on where
/// you opened it*): a project's view, its project's, older ones included; a
/// chat or its Decisions, the one your answers there began with
/// ([Opened.began]) and those the chat opened after it, as its Decisions
/// lists them ([chatDecisionsProvider]); and elsewhere, or where [answered]
/// isn't among them, its own chat's, from that one on too (the owner,
/// 2026-11-16: "Only move automatically to pending decisions from after the
/// one that was opened from the chat, not prior"; L151, L280). The newest
/// first, a pass to the newest after it still reaches those the chat opened
/// between, once that one is answered.
List<Decision> placeOf(
  T Function<T>(ProviderListenable<T> provider) read,
  Decision answered,
  Opened opened,
) {
  final all = read(decisionsProvider).value ?? const <Decision>[];
  final began =
      all.where((each) => each.id == opened.began).firstOrNull ?? answered;
  List<Decision> fromItOn(List<Decision> decisions) => [
    for (final decision in decisions)
      if (_byOpening(decision, began) >= 0) decision,
  ];

  switch (opened.from) {
    case AreaPlace(owner: (final ProjectId project, ProjectPage _))
        when answered.project == project:
      return [
        for (final decision in all)
          if (decision.project == project) decision,
      ];
    case AreaPlace(owner: final ChatId chat) || DecisionsPlace(:final chat):
      final decisions = read(chatDecisionsProvider(chat));
      if (decisions.any((decision) => decision.id == answered.id)) {
        return fromItOn(decisions);
      }
    case AreaPlace():
  }
  return fromItOn(read(chatDecisionsProvider(answered.chat)));
}

/// Where answering [answered] passes on to, of [place], the decisions of
/// where you answered it ([placeOf]): the newest one there that is on you,
/// Not blocking ones included (L280); null with none left.
Decision? nextOnYou(Iterable<Decision> place, Decision answered) =>
    onYouNewestFirst([
      for (final decision in place)
        if (decision.id != answered.id) decision,
    ]).firstOrNull;

/// How many of [place], the decisions of where you answered [answered]
/// ([placeOf]), are left on you, as its list's Waiting on you holds them:
/// a decision as one, and with [pages], a page's questions as one
/// ([entryOf]).
int leftOnYou(
  Iterable<Decision> place,
  Decision answered,
  List<AgentPage>? pages,
) => {
  for (final decision in onYouNewestFirst(place))
    if (decision.id != answered.id) entryOf(decision, pages),
}.length;

/// What of [decisions] waits on you in chat [chat], the newest first, as
/// its entries in Needs you: a decision by its id, and with [pages], a
/// page's questions as one, by their page's.
List<Object> waitingIn(
  Iterable<Decision> decisions,
  ChatId chat,
  List<AgentPage>? pages,
) => {
  for (final decision in waitingOnYou(decisions))
    if (decision.chat == chat) entryOf(decision, pages),
}.toList();

/// [items] in their order, each a decision as [decisionOf] reads it, with
/// [pages] a page's questions gathered as one where the first of them
/// stands: a decision alone, with no page, or a page with its questions in
/// the order given (round 2 of design page 2: Needs you's entries, rlist 1
/// and 8; the Decisions view's page rows, rview 3). A decision's page is
/// [pageOf]'s: the one it's pinned on, unless another is given, as a chat's
/// row takes its topic's ([pageOfTopic]).
List<(AgentPage?, List<T>)> byPage<T>(
  Iterable<T> items,
  Decision Function(T item) decisionOf,
  List<AgentPage>? pages, {
  AgentPage? Function(List<AgentPage> pages, Decision decision) pageOf =
      pageOfQuestion,
}) {
  final grouped = <(AgentPage?, List<T>)>[];
  final onPages = <PageId, List<T>>{};
  for (final item in items) {
    final page = pages == null ? null : pageOf(pages, decisionOf(item));
    if (page == null) {
      grouped.add((null, [item]));
    } else if (onPages[page.id] case final questions?) {
      questions.add(item);
    } else {
      final questions = onPages[page.id] = [item];
      grouped.add((page, questions));
    }
  }
  return grouped;
}

/// [decision]'s entry in Needs you: its page's, with [pages], when it is a
/// question on one of them, else its own.
Object entryOf(Decision decision, List<AgentPage>? pages) {
  final page = pages == null ? null : pageOfQuestion(pages, decision);
  return page == null
      ? ('decision', decision.id.value)
      : ('page', page.id.value);
}
