import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/chat_find.dart' show FoundItem;
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/quoted_words.dart';
import '../model/shortcuts.dart' show MessageChip, trimmedWithChips;
import '../model/time_order.dart';
import '../widgets/held_here.dart';
import '../widgets/reported.dart';
import 'chat_find_state.dart' show chatFindProvider;
import 'chat_models.dart' show chatModelsProvider;
import 'box_lists.dart' show givenPicksProvider;
import 'composer.dart'
    show composerDraftsProvider, composerNotSentProvider, neverReached;
import 'composer_images.dart' show composerImagesProvider;
import 'last_acted.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'pages_elsewhere.dart'
    show PagesElsewhere, openPageElsewhere, pagesThereProvider;
import 'pages_state.dart';
import 'phone_line.dart';
import 'project_decisions.dart' show chatDecisionsProvider;
import '../model/files.dart' show FilesLines;
import '../model/named_file.dart' show FileIn;
import '../model/thread.dart' show YourImage;
import 'draft_sync.dart' show draftSyncProvider, sentFromHere;
import 'files_state.dart'
    show
        filesFrontProvider,
        filesLeftProvider,
        filesOpensProvider,
        filesPlaceProvider,
        FilesOf,
        FilesPlace;
import 'issue_view.dart'
    show IssueOpened, IssueStood, issueInPlace, issueOpenedProvider;
import 'kept_boxes.dart';
import 'keys_place.dart' show keysPlaceProvider;
import 'kept_follow.dart';
import 'list_spots.dart' show ListFolds, listSpotsProvider;
import 'mentions.dart' show mentionMarksProvider;
import 'message_text.dart' show launchLinkProvider;
import 'project_work.dart' show CodeShows, codeShowsProvider;
import 'rail_state.dart';
import 'review_state.dart'
    show ReviewKey, ReviewThreadCard, reviewCardProvider, reviewPlaceProvider;
import 'review_steps.dart' show reviewAskedAtProvider;
import 'frame_change.dart' show laneFitsProvider;
import 'side_widths.dart' show PanelSize;
import 'time.dart' show clockProvider;
import 'routines_state.dart' show chatRoutinesProvider, listsRoutines;
import 'send_to.dart';
import 'sent_once.dart';
import 'trail.dart';

// What the window keeps of the decisions (decisions.md): each one's view,
// read as its panel or its row needs it, the side panel that shows one, and
// what its capture bar shows.

/// What each decision's own read last told, its latest version with its
/// options' bodies, its commits and its thread, by its id, kept in memory
/// for the window's life: a decision you opened before opens on it at
/// once, and its read's snapshot brings what changed (loading.md, *What it
/// read rises in as the face goes*). Of these, a phone keeps those of the
/// open decisions you opened on it, which a start has here from the first
/// ([Backend.decisionsKept]; A619); a computer keeps none past its window.
final decisionViewsKeptProvider = Provider<Map<DecisionId, DecisionView>>(
  (ref) => {...ref.watch(backendProvider).decisionsKept},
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

/// Whether the server told decision [DecisionId]'s own view since it opened
/// ([KeptFollow.told]).
final decisionViewToldProvider = Provider.autoDispose.family<bool, DecisionId>((
  ref,
  id,
) {
  ref.watch(decisionViewProvider(id));
  return ref.read(decisionViewProvider(id).notifier).told;
});

/// Decision [id]'s view as [kept], your edit of its [note], makes it, as the
/// server will (S136; A517): its words in the place of those it had.
Touch<DecisionViewOf> editingOnDecision(
  DecisionId id,
  String note,
  KeptSend kept,
) {
  bool holds(DecisionViewOf held) =>
      held.view.thread.any((entry) => entry.madeBy(kept.sendId));
  return Touch(
    decisionViewActs,
    id,
    makes: (held) => holds(held)
        ? held
        : (
            id: held.id,
            view: held.view.gained(
              DecisionEntry(
                kind: DecisionEntryKind.edit,
                at: kept.at,
                edits: note,
                text: kept.words,
                chips: kept.chips,
              ),
            ),
          ),
    shows: holds,
  );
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
                entry.madeBy(sendId) ||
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
          decision.question.isEmpty
              ? decisionCalled(ref.watch, decision)
              : decision.question,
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
  decisions('Decisions', PanelSize.narrow),
  threads('Threads', PanelSize.narrow),
  code('Code'),

  /// A chat's terminals of yours, its team's (S378; terminal.md, *A chat's
  /// own terminals*): its door stands last, before ⋯.
  terminals('Terminals', PanelSize.terminals),

  /// What a chat's agent does by itself (S682; routines.md, *In its chat*):
  /// its door, the clock, stands after the others.
  routines('Routines', PanelSize.narrow),

  /// What a chat's agent runs beside its turn (A765): with no door, from the
  /// lines at its thread's foot.
  background('In the background', PanelSize.narrow),

  /// An issue of a project's on GitHub (A752; github.md, *An issue, opened*):
  /// with no door, its head its own.
  issue('Issue'),

  /// What was said in a chat (A550; design page 129): from Ctrl+F or the
  /// chat's menu, over what the panel holds, with no door.
  find('Find', PanelSize.narrow);

  const PanelKind(this.label, [this.size = PanelSize.wide]);

  /// Those with a door in the chat's header, in their order.
  static const doors = [pages, decisions, threads, code, terminals, routines];

  /// Its name, as its door and the panel's head say it.
  final String label;

  /// Which of its widths the panel takes as it shows, with Threads' lane beside
  /// it (shell.md, *One side panel*). A list takes that of what it opens.
  final PanelSize size;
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
  ReviewAsked(this.chat, {this.pull, this.project, required this.at});

  /// The chat whose review it is; none for a PR's, which a row opens with
  /// no chat (S567).
  final ChatId? chat;

  /// The PR's number, whose row opened it ([CodeHeld.pull]), and its
  /// [project]; none for a chat's, and no project for one opened from a row
  /// that holds its page.
  final int? pull;
  final ProjectId? project;

  /// When you asked for it, which its steps count from (A662).
  final DateTime at;

  /// The key of its list you pressed before the server said which page it's on,
  /// which its list goes on from there; null for none.
  final picked = ValueNotifier<ReviewKey?>(null);
}

/// What a copy given nothing in a field's place keeps as it was.
const _kept = Object();

/// The issue a side panel holds (A752; github.md, *An issue, opened*):
/// [project]'s, as it [opened], of the [repository] the project read then, in
/// lower case, its threads standing in its margin while [threads], with what
/// [shows] names beside it, as a page's do. Where it goes back to is the
/// trail's ([trailProvider]).
@immutable
class IssueHeld {
  const IssueHeld._(
    this.project, {
    required this.opened,
    required this.repository,
    required this.shows,
    required this.threads,
    this.under = const [],
  });

  /// Issue [number] opening at what [shows] names: at a note, its thread open
  /// beside it; its talk where it [stood], where it stands already.
  IssueHeld.at(
    ProjectId project,
    int number, {
    required String? repository,
    required PageShows shows,
    bool threads = false,
    IssueStood? stood,
  }) : this._(
         project,
         opened: IssueOpened(
           number: number,
           from: ProjectPage.issues,
           note: switch (shows) {
             PageNoteShows(:final note) => note,
             _ => null,
           },
           stood: stood,
         ),
         repository: repository,
         shows: shows,
         threads: threads || shows is! PageList,
       );

  final ProjectId project;

  /// Its number and the note it opened on, by this opening: opened again on
  /// that note, the talk goes to its words again (A751).
  final IssueOpened opened;
  final String? repository;
  final PageShows shows;
  final bool threads;

  /// The issues whose words led to it, one to the next, the last the one it was
  /// opened from (A770): each stands as you left it, for ‹ to come back to, as
  /// the files names opened over others do ([CodeHeld.named]).
  final List<IssueHeld> under;

  int get number => opened.number;

  /// The place it is, which the trail knows it by.
  Place get place => (PlaceKind.issue, (project, number));

  /// It showing [shows] beside it, its threads in its margin while [threads].
  IssueHeld showing(PageShows shows, {required bool threads}) => IssueHeld._(
    project,
    opened: opened,
    repository: repository,
    shows: shows,
    threads: threads,
    under: under,
  );

  /// It opened from the words of [issue], which stands under it with those
  /// under that: a place stands once, so none of them is this one.
  IssueHeld over(IssueHeld issue) => _with([
    for (final each in [...issue.under, issue._with(const [])])
      if (each.place != place) each,
  ]);

  /// The one under it as it goes, those that led to that still under it; null
  /// for one that no issue's words led to.
  IssueHeld? get uncovered => under.isEmpty
      ? null
      : under.last._with(under.sublist(0, under.length - 1));

  IssueHeld _with(List<IssueHeld> under) => IssueHeld._(
    project,
    opened: opened,
    repository: repository,
    shows: shows,
    threads: threads,
    under: under,
  );

  @override
  bool operator ==(Object other) =>
      other is IssueHeld &&
      other.project == project &&
      other.opened == opened &&
      other.repository == repository &&
      other.shows == shows &&
      other.threads == threads &&
      listEquals(other.under, under);

  @override
  int get hashCode => Object.hash(
    project,
    opened,
    repository,
    shows,
    threads,
    Object.hashAll(under),
  );
}

/// What Code holds in a side panel (A156; review.md, *Round 4*, Where a
/// review opens): the chat whose code its door opens, [of], which it
/// shows as its Work or its Files say, [shows]; a review, [review], with
/// what shows beside it, [reviewShows], how many times you picked where it
/// goes, [reviewGoes], and whether its threads stand open, [reviewThreads],
/// as a page's do; and the opening of a review the server is answering,
/// [reviewing] (A132), over what it held; and the files names opened over all
/// of it, [named] (A529). Where a review goes back to is the trail's
/// ([trailProvider]), as where a named file does.
@immutable
class CodeHeld {
  const CodeHeld({
    this.of,
    this.shows = CodeShows.work,
    this.review,
    this.pull,
    this.pullOf,
    this.reviewShows = const PageList(),
    this.reviewGoes = 0,
    this.reviewThreads = false,
    this.reviewing,
    this.from,
    this.named = const [],
  });

  /// The chat whose code its door opened here, kept under a review for you to
  /// come back to; null while it never did.
  final ChatId? of;

  /// The files names opened over all else it holds, which stands as you left
  /// it under them, each open from a place of its own ([trailProvider]): the
  /// last is the one that shows (A529).
  final List<FilesOf> named;

  /// The chat whose Code door gave [review] the window in the project's
  /// Code, which Collapse docks it back beside, in that door (round 4's
  /// rule 2); null for one opened anywhere else.
  final ChatId? from;
  final CodeShows shows;
  final PageId? review;

  /// The number of the PR [review] is of, as the row of its project's lists
  /// that opened it named it; null for a review opened anywhere else.
  final int? pull;

  /// The project whose PR [pull] is; null for the one whose view it stands
  /// beside (A770).
  final ProjectId? pullOf;
  final PageShows reviewShows;
  final int reviewGoes;
  final bool reviewThreads;
  final ReviewAsked? reviewing;

  /// The PR whose review stands in the panel, or is on its way there, whose
  /// row its list marks (A659); none under a file a name opened.
  int? get pullShown => named.isNotEmpty
      ? null
      : reviewing != null
      ? reviewing!.pull
      : pull;

  /// The project [pullShown] is of, as [pullOf] says it.
  ProjectId? get pullShownOf => reviewing != null ? reviewing!.project : pullOf;

  /// Whether it holds something: a chat's code, a review, one on its way, or
  /// a file a name opened.
  bool get holds =>
      of != null || review != null || reviewing != null || named.isNotEmpty;

  /// It, with what's given in its place.
  CodeHeld _with({
    CodeShows? shows,
    PageShows? reviewShows,
    bool? reviewThreads,
    Object? reviewing = _kept,
    List<FilesOf>? named,
  }) => CodeHeld(
    of: of,
    shows: shows ?? this.shows,
    review: review,
    pull: pull,
    pullOf: pullOf,
    reviewShows: reviewShows ?? this.reviewShows,
    reviewGoes: reviewGoes,
    reviewThreads: reviewThreads ?? this.reviewThreads,
    reviewing: identical(reviewing, _kept)
        ? this.reviewing
        : reviewing as ReviewAsked?,
    from: from,
    named: named ?? this.named,
  );

  /// It holding [review], what [shows] names beside it, the review on its
  /// way it held gone; still given the window a chat's door gave it, and of
  /// the PR it was, while it's the one it was. [asked] is its opening, by the
  /// row or the number of its PR.
  CodeHeld _reviewing(
    PageId review, {
    required PageShows shows,
    ReviewAsked? asked,
  }) {
    final same = review == this.review;
    final named = asked?.pull != null;
    return CodeHeld(
      of: of,
      shows: this.shows,
      review: review,
      pull: named ? asked!.pull : (same ? pull : null),
      pullOf: named ? asked!.project : (same ? pullOf : null),
      reviewShows: shows,
      reviewGoes: reviewGoes + 1,
      reviewThreads: shows is! PageList,
      from: same ? from : null,
    );
  }

  /// It holding [of]'s code, its work or its files, in place of the review
  /// and the files names opened it held.
  CodeHeld _listing(ChatId of) =>
      CodeHeld(of: of, shows: of == this.of ? shows : CodeShows.work);

  /// It without its review, nor a file a name opened.
  CodeHeld _withoutReview() => CodeHeld(of: of, shows: shows);

  /// It with [file] on show, in front of the others names opened, over all
  /// else it holds, which stands as you left it, but for a review on its way,
  /// whose place it takes (A529).
  CodeHeld _fronting(FilesOf file) => _with(
    reviewing: null,
    named: [
      for (final each in named)
        if (each != file) each,
      file,
    ],
  );

  @override
  bool operator ==(Object other) =>
      other is CodeHeld &&
      other.of == of &&
      other.shows == shows &&
      other.review == review &&
      other.pull == pull &&
      other.pullOf == pullOf &&
      other.from == from &&
      listEquals(other.named, named) &&
      other.reviewShows == reviewShows &&
      other.reviewGoes == reviewGoes &&
      other.reviewThreads == reviewThreads &&
      other.reviewing == reviewing;

  @override
  int get hashCode => Object.hash(
    of,
    shows,
    review,
    pull,
    pullOf,
    reviewShows,
    reviewGoes,
    reviewThreads,
    reviewing,
    from,
    Object.hashAll(named),
  );
}

/// A chat's Find as its panel holds it (A550), over what it showed, which it
/// gives back as Find closes: the chat it looks through, [of]; whether the
/// chat shows at one it found, as a tap on it on the phone has it, its head
/// keeping the words there ([inChat]); and which side had the window before
/// ([hadWindow]; [SidePanel.hasWindow]), docked by Find for the chat to show
/// beside it.
@immutable
class FindHeld {
  const FindHeld(this.of, {this.inChat = false, this.hadWindow});

  final ChatId of;
  final bool inChat;
  final ActedIn? hadWindow;

  /// It with the chat at one it found, or its list again.
  FindHeld showing({required bool inChat}) =>
      FindHeld(of, inChat: inChat, hadWindow: hadWindow);

  @override
  bool operator ==(Object other) =>
      other is FindHeld &&
      other.of == of &&
      other.inChat == inChat &&
      other.hadWindow == hadWindow;

  @override
  int get hashCode => Object.hash(of, inChat, hadWindow);
}

/// What In the background holds (A765, A766): what the agent of a chat, [of],
/// runs beside its turn, in a list, some of its commands [unfolded] there
/// (A810), or, of it, the subagents' runs you [opened], each from the one before
/// it, as one from the one that started it.
@immutable
class BackgroundHeld {
  const BackgroundHeld(
    this.of, {
    this.opened = const [],
    this.unfolded,
    this.brings,
  });

  final ChatId of;

  /// The runs you opened, by their subagents' ids.
  final List<String> opened;

  /// The commands that stand unfolded in the list, by their ids, the one you
  /// unfolded last at the end; null until the list has shown, which unfolds one
  /// that runs alone ([SidePanels.settleCommands]).
  final List<String>? unfolded;

  /// The one of [unfolded] that the list comes for, as the foot named it or a
  /// window before had it, which it brings into sight once as it shows; null for
  /// none.
  final String? brings;

  /// The run that shows, as a place; null while the list does.
  Place? get shown => opened.isEmpty ? null : _placeOf(opened.last);

  /// Each run it holds, as a place.
  Iterable<Place> get places => opened.map(_placeOf);

  Place _placeOf(String id) => (PlaceKind.subagent, (chat: of, id: id));

  /// It with the run of the subagent [id] opened [from] one it holds, over that;
  /// else alone.
  BackgroundHeld opening(String id, {Place? from}) {
    final under = opened.indexWhere((each) => _placeOf(each) == from) + 1;
    return _with(
      opened: [
        for (final each in opened.take(under))
          if (each != id) each,
        id,
      ],
    );
  }

  /// It back at [place], what was opened from it gone.
  BackgroundHeld backAt(Place place) => _with(
    opened: opened.sublist(
      0,
      opened.lastIndexWhere((each) => _placeOf(each) == place) + 1,
    ),
  );

  /// It without the run opened last.
  BackgroundHeld get back =>
      _with(opened: opened.sublist(0, opened.length - 1));

  /// Its list, its commands folded and unfolded as they stood.
  BackgroundHeld get listed => _with(opened: const []);

  /// Its list come for the command [id], unfolded with those that stood so.
  BackgroundHeld bringing(String id) => BackgroundHeld(
    of,
    unfolded: [
      for (final each in unfolded ?? const <String>[])
        if (each != id) each,
      id,
    ],
    brings: id,
  );

  /// It with these commands [unfolded] in the list.
  BackgroundHeld unfolding(List<String> unfolded) =>
      BackgroundHeld(of, opened: opened, unfolded: unfolded);

  BackgroundHeld _with({required List<String> opened}) =>
      BackgroundHeld(of, opened: opened, unfolded: unfolded);

  @override
  bool operator ==(Object other) =>
      other is BackgroundHeld &&
      other.of == of &&
      listEquals(other.opened, opened) &&
      listEquals(other.unfolded, unfolded) &&
      other.brings == brings;

  @override
  int get hashCode => Object.hash(
    of,
    Object.hashAll(opened),
    unfolded == null ? null : Object.hashAll(unfolded!),
    brings,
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

/// Threads beside what its panel holds, in a lane of its own between the
/// chat and the panel, on a window with room for it (threads.md, *A lane on
/// a wide window*; threads-lane/p1 A; [laneFitsProvider]).
@immutable
class ThreadsLane {
  const ThreadsLane({this.waits = false, this.expanded = false});

  /// Whether the window has no room for it now: Threads shares the panel
  /// until it has, over what the panel held ([SidePanel.over]).
  final bool waits;

  /// Whether Expand gave it the whole window.
  final bool expanded;

  @override
  bool operator ==(Object other) =>
      other is ThreadsLane &&
      other.waits == waits &&
      other.expanded == expanded;

  @override
  int get hashCode => Object.hash(waits, expanded);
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
    this.lane,
    this.over,
    this.code = const CodeHeld(),
    this.terminalsOf,
    this.background,
    this.routines,
    this.issue,
    this.find,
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

  /// The chat whose pages Pages lists (design page 9, *The chat's pages*);
  /// null while it holds a page or a site, whose way back is the trail's
  /// ([trailProvider]).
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

  /// Threads' lane beside the panel, where Threads opened with room for it;
  /// null where it's closed, or opened in the panel ([laneOpen]).
  final ThreadsLane? lane;

  /// The kind Threads took the place of as it opened in the panel, which
  /// shows again once Threads stands in its lane, or closes having come from
  /// there; null for none.
  final PanelKind? over;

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

  /// What In the background holds (A765); null for nothing.
  final BackgroundHeld? background;

  /// The chat whose routines Routines holds, and the one of them opened, by
  /// its name, which is its own there; none for what its door opens on, its
  /// list, or its only one (routines.md, *In its chat*). Null for no chat.
  final ({ChatId of, String? name})? routines;

  /// The issue it holds (A752); null for none.
  final IssueHeld? issue;

  /// The chat's Find, over all else it holds, which it leaves as it is
  /// (A550); null while it's closed. What else the panel goes to show closes
  /// it.
  final FindHeld? find;

  /// The review on its way, while Code shows, a chat's or a PR's, which no
  /// chat holds ([ReviewAsked.chat]).
  ReviewAsked? get reviewAsked =>
      shows == PanelKind.code ? code.reviewing : null;

  /// The chat whose review is on its way, while Code shows.
  ChatId? get reviewShown => reviewAsked?.chat;

  /// The review that shows, while Code does, with none on its way over it, nor
  /// a file a name opened.
  PageId? get reviewPageShown =>
      shows == PanelKind.code && code.reviewing == null && namedShown == null
      ? code.review
      : null;

  /// The chat whose Code door gave its review the window, in the project's
  /// Code ([CodeHeld.from]), while Code shows: the window's body still has
  /// it in that chat's panel. Null for any other.
  ChatId? get givenBy =>
      shows == PanelKind.code && code.review != null && namedShown == null
      ? code.from
      : null;

  /// This, a chat's panel, its Code showing what the project's, [given] the
  /// window, does, the rest as it was ([givenBy]): docked as it was, so
  /// that nothing behind its Code builds again for the window its Code has
  /// ([whole]).
  SidePanel giving(SidePanel given) =>
      _showing(kind: PanelKind.code, code: given.code);

  /// Whether it has the whole window: [expanded], or its Code given it, the
  /// rest of it docked as it stood ([givenBy]; A353).
  bool get whole => expanded || givenBy != null;

  /// Whether the panel has the whole window, or Threads' lane does.
  bool get fillsWindow => open && whole || laneOpen && lane!.expanded;

  /// The chat whose code shows, its work, its files or the file a name
  /// opened, while Code does with no review over it, nor one on its way.
  ChatId? get codeShown =>
      namedShown?.chat ??
      (shows == PanelKind.code && code.review == null && code.reviewing == null
          ? code.of
          : null);

  /// The file a name opened that shows, by whose it is, while Code shows it
  /// (A529).
  FilesOf? get namedShown => shows == PanelKind.code && code.reviewing == null
      ? code.named.lastOrNull
      : null;

  /// The chat whose Code door's own Files show, while Code does.
  ChatId? get codeFilesShown =>
      code.shows == CodeShows.files && namedShown == null ? codeShown : null;

  /// Whether [files], a chat's, show: its Code door's own, or those a name
  /// opened.
  bool showsFiles(FilesOf files) =>
      files.named ? namedShown == files : codeFilesShown == files.chat;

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

  /// Whether Threads has something in the panel: a chat's threads, but in
  /// their lane.
  bool get hasThreads => threadsOf != null && !laneOpen;

  /// Whether Threads stands in its lane, beside the panel or a panel closed.
  bool get laneOpen => threadsOf != null && lane != null && !lane!.waits;

  /// Whether what the panel holds, given the window, covers the lane.
  bool get _coversLane => open && whole && !lane!.expanded;

  /// Whether the lane, given the window, covers what the panel holds.
  bool get _laneCovers => laneOpen && lane!.expanded;

  /// The side Expand gave the window, the panel or Threads ([ActedIn.lane]),
  /// in its lane or sharing the panel; null for none. While a chat's Find
  /// shows over them, the one that had it as that opened.
  ActedIn? get hasWindow => _laneCovers
      ? ActedIn.lane
      : find != null
      ? find!.hadWindow
      : !open || !expanded
      ? null
      : shows == PanelKind.threads
      ? ActedIn.lane
      : ActedIn.panel;

  /// Threads as its lane shows it, a panel that holds nothing else; null
  /// while it's closed.
  SidePanel? get laneShown => laneOpen
      ? SidePanel(
          kind: PanelKind.threads,
          threadsOf: threadsOf,
          threadShows: threadShows,
          threadsOpen: threadsOpen,
          expanded: lane!.expanded,
        )
      : null;

  /// It without what stands in its lane, as the panel beside it shows.
  SidePanel get besideLane => laneOpen ? _withoutThreads() : this;

  /// It closed, what stands in its lane staying there.
  SidePanel get closed =>
      laneOpen ? const SidePanel()._threadsFrom(this) : const SidePanel();

  /// Whether anything of it shows: the panel, or Threads' lane.
  bool get stands => open || laneOpen;

  /// Whether Code has something: a chat's code, a review, or one on its
  /// way.
  bool get hasCode => code.holds;

  /// Whether Terminals has something: a chat's terminals.
  bool get hasTerminals => terminalsOf != null;

  /// Whether In the background has something: a chat's list, or one of it opened.
  bool get hasBackground => background != null;

  /// Whether Routines has something: a chat's routines.
  bool get hasRoutines => routines != null;

  /// Whether it holds an issue.
  bool get hasIssue => issue != null;

  /// The kinds it has something for.
  Set<PanelKind> get held => {
    if (hasPages) PanelKind.pages,
    if (hasDecisions) PanelKind.decisions,
    if (hasThreads) PanelKind.threads,
    if (hasCode) PanelKind.code,
    if (hasTerminals) PanelKind.terminals,
    if (hasRoutines) PanelKind.routines,
    if (hasBackground) PanelKind.background,
    if (hasIssue) PanelKind.issue,
    if (find != null) PanelKind.find,
  };

  /// Whether it is open: it holds a decision, a chat's decisions, a page, a
  /// web page, a chat's pages, a chat's threads, what Code holds, a chat's
  /// terminals, routines or what its agent runs in the background, an issue,
  /// or its Find.
  bool get open => held.isNotEmpty;

  /// The PR whose review it shows, or is reading, by its number
  /// ([CodeHeld.pullShown]; A659); null for anything else.
  int? get pullShown => shows == PanelKind.code ? code.pullShown : null;

  /// Whether it shows, or is reading, the review of project [project]'s PR
  /// [number], beside [owner]'s view: another project's can be numbered the
  /// same (A770).
  bool showsPull(ProjectId project, int number, {required Object? owner}) =>
      pullShown == number &&
      project ==
          (code.pullShownOf ??
              switch (owner) {
                (final ProjectId id, ProjectPage _) => id,
                _ => project,
              });

  /// The kind that shows: Find while it holds it; else the one gone to,
  /// while it has something, else another that has: Pages, Decisions,
  /// Threads, Code, Terminals, Routines, In the background, then an issue.
  PanelKind get shows => switch (kind) {
    _ when find != null => PanelKind.find,
    PanelKind.pages when hasPages => PanelKind.pages,
    PanelKind.decisions when hasDecisions => PanelKind.decisions,
    PanelKind.threads when hasThreads => PanelKind.threads,
    PanelKind.code when hasCode => PanelKind.code,
    PanelKind.terminals when hasTerminals => PanelKind.terminals,
    PanelKind.routines when hasRoutines => PanelKind.routines,
    PanelKind.background when hasBackground => PanelKind.background,
    PanelKind.issue when hasIssue => PanelKind.issue,
    _ when hasPages => PanelKind.pages,
    _ when hasThreads && !hasDecisions => PanelKind.threads,
    _ when hasCode && !hasDecisions => PanelKind.code,
    _ when hasTerminals && !hasDecisions => PanelKind.terminals,
    _ when hasRoutines && !hasDecisions => PanelKind.routines,
    _ when hasBackground && !hasDecisions => PanelKind.background,
    _ when hasIssue && !hasDecisions => PanelKind.issue,
    _ => PanelKind.decisions,
  };

  /// The chat whose threads show, while Threads does, in the panel or in its
  /// lane, unless what the panel holds covers that.
  ChatId? get threadsShown => laneOpen
      ? (_coversLane ? null : threadsOf)
      : shows == PanelKind.threads
      ? threadsOf
      : null;

  /// The chat whose terminals show, while Terminals does.
  ChatId? get terminalsShown =>
      shows == PanelKind.terminals ? terminalsOf : null;

  /// The chat whose list of what its agent runs in the background shows, while
  /// In the background does, with none of it opened.
  ChatId? get backgroundShown =>
      shows == PanelKind.background && background!.opened.isEmpty
      ? background!.of
      : null;

  /// The one of what a chat's agent ran beside its turn that shows opened, while
  /// In the background does (A766).
  Place? get runShown =>
      shows == PanelKind.background ? background!.shown : null;

  /// The chat whose routines show, while Routines does.
  ChatId? get routinesShown =>
      shows == PanelKind.routines ? routines?.of : null;

  /// The issue that shows, while no other kind does (A752).
  IssueHeld? get issueShown => shows == PanelKind.issue ? issue : null;

  /// The chat whose Find shows.
  ChatId? get findShown => find?.of;

  /// It as it was before the chat's Find opened over it.
  SidePanel get underFind => switch (find) {
    final find? => _finding(
      null,
      expanded: false,
    )._givingWindow(find.hadWindow),
    null => this,
  };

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

  /// The things it holds, one of a kind, but the files names opened and the
  /// issues whose words led to one another, each open from a place of its own
  /// ([trailProvider]); a review by its page.
  Set<Place> get things => {
    if (decision case final id?) (PlaceKind.decision, id),
    if (agentPage case final id?) (PlaceKind.page, id),
    if (webPage != null) (PlaceKind.site, webFrom),
    if (newPageOf case final chat?) (PlaceKind.newPage, chat),
    if (code.review case final id?) (PlaceKind.page, id),
    if (code.reviewing != null) (PlaceKind.reviewAsked, null),
    for (final files in code.named) (PlaceKind.file, files),
    if (routines?.name case final name?) (PlaceKind.routine, name),
    ...?background?.places,
    if (issue case final held?) ...[
      held.place,
      for (final under in held.under) under.place,
    ],
  };

  /// The one of its [things] that shows; null while a list, a chat's threads or
  /// its terminals do, or nothing.
  Place? get thingShown => switch (shows) {
    PanelKind.decisions => switch (decision) {
      final id? => (PlaceKind.decision, id),
      null => null,
    },
    PanelKind.pages when webPage != null => (PlaceKind.site, webFrom),
    PanelKind.pages => switch ((agentPage, newPageOf)) {
      (final id?, _) => (PlaceKind.page, id),
      (_, final chat?) => (PlaceKind.newPage, chat),
      _ => null,
    },
    PanelKind.code when code.reviewing != null => (PlaceKind.reviewAsked, null),
    PanelKind.code when namedShown != null => (PlaceKind.file, namedShown),
    PanelKind.code => switch (code.review) {
      final id? => (PlaceKind.page, id),
      null => null,
    },
    PanelKind.routines => switch (routines?.name) {
      final name? => (PlaceKind.routine, name),
      null => null,
    },
    PanelKind.background => runShown,
    PanelKind.issue => issue?.place,
    PanelKind.threads || PanelKind.terminals || PanelKind.find => null,
  };

  /// The place it shows: [thingShown], or a chat's list, its threads or its
  /// terminals; null while it's closed.
  Place? get placeShown => !open
      ? null
      : thingShown ??
            switch (shows) {
              PanelKind.pages => (PlaceKind.pages, pagesOf),
              PanelKind.decisions => (PlaceKind.decisions, decisionsOf),
              PanelKind.threads => (PlaceKind.threads, threadsOf),
              PanelKind.code => (PlaceKind.code, code.of),
              PanelKind.terminals => (PlaceKind.terminals, terminalsOf),
              PanelKind.routines => (PlaceKind.routines, routines?.of),
              PanelKind.background => (PlaceKind.background, background?.of),
              PanelKind.issue => null,
              PanelKind.find => (PlaceKind.find, findShown),
            };

  /// It as Back leaves it: what shows gone ([_left]), and [from], the place
  /// that was opened from, showing in its place, as it stood; closed where
  /// that's the chat area, or no more in it. One function shows a place, for
  /// ‹, Escape, the phone's Back and an answer with none left.
  SidePanel backTo(Place from) {
    final left = _left();
    return switch (from) {
      (PlaceKind.pages, final ChatId chat) => left._listing(
        chat,
        expanded: expanded,
      ),
      (PlaceKind.decisions, final ChatId chat) => left._listingDecisions(chat),
      (PlaceKind.code, final ChatId chat) => left._showing(
        kind: PanelKind.code,
        code: left.code._listing(chat),
      ),
      (PlaceKind.routines, final ChatId chat) => left._routining(
        chat,
        null,
        stays: true,
      ),
      (PlaceKind.threads, _) when left.hasThreads => left._showing(
        kind: PanelKind.threads,
      ),
      (PlaceKind.terminals, _) when left.hasTerminals => left._showing(
        kind: PanelKind.terminals,
      ),
      (PlaceKind.background, final ChatId chat) => left._showing(
        kind: PanelKind.background,
        background: background?.of == chat
            ? background!.listed
            : BackgroundHeld(chat),
      ),
      (PlaceKind.subagent, _)
          when left.background?.places.contains(from) ?? false =>
        left._showing(
          kind: PanelKind.background,
          background: left.background!.backAt(from),
        ),
      (PlaceKind.decision, final DecisionId id) when left.decision == id =>
        left._showing(kind: PanelKind.decisions),
      (PlaceKind.page, final PageId id) when left.agentPage == id =>
        left._showing(kind: PanelKind.pages, webPage: null),
      (PlaceKind.page, final PageId id) when left.code.review == id =>
        left._showing(
          kind: PanelKind.code,
          code: left.code._with(named: const []),
        ),
      (PlaceKind.file, final FilesOf files)
          when left.code.named.contains(files) =>
        left._showing(kind: PanelKind.code, code: left.code._fronting(files)),
      (PlaceKind.site, _) when left.webPage != null => left._showing(
        kind: PanelKind.pages,
      ),
      (PlaceKind.newPage, final ChatId chat) when left.newPageOf == chat =>
        left._showing(kind: PanelKind.pages),
      (PlaceKind.routine, final String name) when left.routines?.name == name =>
        left._showing(kind: PanelKind.routines),
      (PlaceKind.issue, _) when left.issue?.place == from => left._showing(
        kind: PanelKind.issue,
      ),
      _ => closed,
    };
  }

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
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
    find: find,
  );

  @override
  bool operator ==(Object other) =>
      other is SidePanel && other.spot == spot && other.showsAs(this);

  /// Whether it shows what [other] does, wherever the page of either opens
  /// ([spot]), which only a page's pane made anew goes by.
  bool showsAs(SidePanel other) =>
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
      other.webPage == webPage &&
      other.webFrom == webFrom &&
      other.decisionsOf == decisionsOf &&
      other.threadsOf == threadsOf &&
      other.threadShows == threadShows &&
      setEquals(other.threadsOpen, threadsOpen) &&
      other.lane == lane &&
      other.over == over &&
      other.code == code &&
      other.terminalsOf == terminalsOf &&
      other.background == background &&
      other.routines == routines &&
      other.issue == issue &&
      other.find == find;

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
      lane,
      over,
      code,
      terminalsOf,
      background,
      routines,
      issue,
      find,
    ),
  );
}

/// The chat whose sites stand in the head of [panel], [owner]'s, beside
/// the page of Ruddr's it holds or as the site on screen (live.md, *Round
/// 2: the head beside the page*): the chat its site was opened from, else,
/// in a chat's panel, that chat, else [pageChat], the chat its page belongs
/// to.
ChatId? sitesChatOf(SidePanel panel, Object? owner, {ChatId? pageChat}) =>
    panel.webFrom ?? (owner is ChatId ? owner : pageChat);

/// Whether a review in [owner]'s panel was opened from a lane, a PR's row's
/// in its project's PRs or an issue's badge's in its Issues. It opens beside
/// it (A659); given the window, its ‹ goes back to the lane at once, as you
/// left it, and Collapse docks it beside it again.
bool _inLane(Object? owner) => switch (owner) {
  (_, ProjectPage.pullRequests || ProjectPage.issues) => true,
  _ => false,
};

/// Where Escape goes up to from a page, one level at a time (navigation.md,
/// *‹ goes up one level*; A79); the page bar's ‹ leaves the page from any
/// of them (L115).
enum PageUp {
  /// From a question or a focused thread in the margin, to its cards.
  toThreads,

  /// From the cards in the margin, to the page alone.
  toPage,

  /// From the page, to where it was opened from.
  leaves,
}

/// Where a page showing [shows] beside it, its threads in the margin while
/// [threads], goes up to ([PageUp]).
PageUp pageUpOf(PageShows shows, {required bool threads}) => switch (shows) {
  PageList() when threads => PageUp.toPage,
  PageList() => PageUp.leaves,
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

/// What its page opens at for a call of [question] (S874): [question] while
/// it's on you, else the first of the page's that is, in the order they were
/// opened, since its notification stands for them too; and [question] still
/// with none. While the phone shows your decisions as it kept them (A619),
/// which of several waits is your PC's to say: the page alone, until it does
/// ([SidePanels._choose]; A674).
PageShows _calledTo(
  T Function<T>(ProviderListenable<T> provider) reads,
  DecisionId question,
) {
  final decisions = reads(decisionsProvider).value ?? const <Decision>[];
  final row = decisions.where((each) => each.id == question).firstOrNull;
  if (row == null) return PageQuestionShows(question);
  final others = decisions.where(
    (each) =>
        each.id != question &&
        each.onYou &&
        each.onPage &&
        each.project == row.project &&
        each.topic == row.topic,
  );
  if (others.isEmpty) return PageQuestionShows(question);
  if (!reads(serverToldProvider(KeptList.decisions))) return const PageList();
  return PageQuestionShows(row.onYou ? question : others.first.id);
}

/// The page a decision was asked on, which it opens with (L56): none for one
/// asked alone or on an issue, which opens alone, or until it's [known]: before
/// the lists come, or while the page its row says it's pinned to
/// ([Decision.onPage]) isn't listed yet, however long the lists have been in.
typedef AskedOn = ({PageId? page, bool known});

/// [id]'s [AskedOn], from the lists as [reads] has them. What runs as a list
/// tells its news reads it with this, never by [askedOnProvider], which the
/// same news may not have reached yet.
AskedOn askedOn(
  T Function<T>(ProviderListenable<T> provider) reads,
  DecisionId id,
) {
  final row = reads(
    decisionsProvider,
  ).value?.where((each) => each.id == id).firstOrNull;
  if (row == null) return (page: null, known: false);
  if (!row.onPage) return (page: null, known: true);
  AgentPage? among(StreamProvider<List<AgentPage>> pages) =>
      pageOfQuestion(reads(pages).value ?? const [], row);
  final page = among(agentPagesProvider)?.id;
  return (page: page, known: page != null || among(issuePagesProvider) != null);
}

/// Decision [DecisionId]'s [askedOn], as it changes.
final askedOnProvider = Provider.autoDispose.family<AskedOn, DecisionId>(
  (ref, id) => askedOn(ref.watch, id),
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
    ref.listen(panelOwnerProvider, (left, _) {
      _leave(left);
      _goOn();
    });
    // A review is never a page (A156): one a panel holds as a page, as
    // Reopen handed it over or before its row said it's a review, moves to
    // Code once its row comes, from the server's list or its chat's model.
    void heldAnew() {
      _goOn();
      for (final MapEntry(key: owner, value: panel) in state.entries) {
        _put(owner, panel);
      }
    }

    ref.listen(agentPagesProvider, (_, _) => heldAnew());
    ref.listen(heldPagesProvider, (_, _) => heldAnew());
    // Threads takes its lane, or shares the panel, as the window has room.
    ref.listen(laneFitsProvider, (_, _) => heldAnew());
    // Nor is an issue (A751): one held as a page is held as its issue beside
    // its chat, once its row comes, else it goes, the one in front of you on to
    // its issue. An issue goes as its project reads another repository
    // ([_itsIssue]).
    ref.listen(issuePagesProvider, (_, _) => heldAnew());
    ref.listen(projectsProvider, (_, _) => heldAnew());
    // Nor is a page's question a decision alone (L56): one opened before the
    // lists had it, as a notification that starts Ruddr opens it, goes to its
    // page once they do ([_onItsPage]).
    ref.listen(decisionsProvider, (_, _) {
      heldAnew();
      _choose();
    });
    final start = ref.read(startPanelsProvider);
    if (start.isEmpty) return const {};
    Place from(Object? owner, Place thing) =>
        ref.read(trailProvider.notifier).of(owner, thing).from;
    // What the window it replaced showed that has gone since goes, as near
    // as it stands, once the window reads the server's first lists (A54).
    var went = false;
    void pagesGo() {
      final told = [
        agentPagesProvider,
        issuePagesProvider,
      ].map((list) => ref.read(list).value).toList();
      if (went || told.contains(null)) return;
      went = true;
      bool gone(PageId? id) =>
          id != null &&
          !told.any((pages) => pages!.any((each) => each.id == id));
      for (final MapEntry(key: owner, value: started) in start.entries) {
        var panel = state[owner];
        if (panel == null) continue;
        // Each goes back to the list it was picked from, as its ‹ does.
        if (panel.agentPage case final id?
            when started.agentPage == id && gone(id)) {
          panel = panel._withoutPage(from(owner, (PlaceKind.page, id)));
        }
        if (panel.code.review case final id?
            when started.code.review == id && gone(id)) {
          panel = panel._withoutReview(from(owner, (PlaceKind.page, id)));
        }
        _put(owner, panel);
      }
    }

    _onFirst(agentPagesProvider, (_) => pagesGo());
    _onFirst(issuePagesProvider, (_) => pagesGo());
    _onFirst(decisionsProvider, (decisions) {
      bool gone(DecisionId? id) =>
          id != null && !decisions.any((each) => each.id == id);
      for (final MapEntry(key: owner, value: started) in start.entries) {
        var panel = state[owner];
        if (panel == null) continue;
        if (panel.decision case final id?
            when started.decision == id && gone(id)) {
          panel = panel._withoutDecision(from(owner, (PlaceKind.decision, id)));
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
        owner: _asCode(panel)._laidIn(fits: ref.read(laneFitsProvider)),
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

  /// Keeps [panel] as [owner]'s, a question it shows alone on its page
  /// ([_onItsPage]), a review it holds as a page under Code ([_asCode]), an
  /// issue's page as its issue ([_asIssue]), and an issue only while it's its
  /// project's ([_itsIssue]); one that holds nothing goes.
  void _put(Object? owner, SidePanel given) {
    final panel = _itsIssue(
      _asIssue(owner, _asCode(_onItsPage(owner, given))),
    )._laidIn(fits: ref.read(laneFitsProvider));
    if (state[owner] == panel) return;
    ref.read(trailProvider.notifier).holds(owner, panel.things);
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != owner) key: value,
      if (panel.stands) owner: panel,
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

  /// [panel] with the page it holds under Code once its row, as it's told
  /// ([pageRowTold]), says it's a review, which is never a page (A156); else as
  /// it is.
  SidePanel _asCode(SidePanel panel) {
    final page = panel.agentPage;
    if (page == null) return panel;
    // A review no chat holds stands where its PR's row opened it, in no
    // chat's panel (S567).
    return switch (pageRowTold(ref.read, page)) {
      AgentPage(review: true, chat: _?) => panel._reviewToCode(),
      _ => panel,
    };
  }

  /// The page in front of you goes on to its issue, at the note it was at, once
  /// its row says it's one's (A751): opened before its row came, or brought back
  /// as Ruddr started, its place has shown the app's waiting face meanwhile
  /// ([pageNamedProvider]). It goes once what told of it has been heard. Beside
  /// its chat, it's the panel that holds the issue then ([_asIssue]).
  void _goOn() {
    final owner = ref.read(panelOwnerProvider);
    final panel = state[owner];
    final page = panel?.agentPage;
    if (panel == null || page == null) return;
    final row = pageRowTold(ref.read, page);
    final issue = row == null ? null : _issueOf(row);
    if (issue == null || _goesOnLater(owner)) return;
    scheduleMicrotask(() {
      if (!ref.mounted || ref.read(panelOwnerProvider) != owner) return;
      if (state[owner] case final held?) _put(owner, held);
      if (panel.pageShown == page && state[owner]?.issueShown == null) {
        _openIssueOver(ref, owner, issue, shows: panel.pageShows);
      }
    });
  }

  /// Whether [owner]'s panel keeps its issue's page for now, to go on to the
  /// issue ([_goOn], [_asIssue]) once its chat, which Ruddr opens on, came in,
  /// and the projects did.
  bool _goesOnLater(Object? owner) =>
      owner is ChatId && ref.read(comingChatProvider) == owner ||
      !ref.read(projectsProvider).hasValue;

  /// [panel] with the page it holds as its issue, at the note it was at, once
  /// its row, as it's told ([pageRowTold]), says it's one's, which no page's
  /// pane shows (A751): beside its chat, opened from where the page was
  /// ([_besideChat]; A752); anywhere else without it, back to where that was
  /// opened from, what's in front of you going on ([_goOn], [_goesOnLater]).
  /// Else as it is.
  SidePanel _asIssue(Object? owner, SidePanel panel) {
    final page = panel.agentPage;
    final row = page == null ? null : pageRowTold(ref.read, page);
    final issue = row == null ? null : _issueOf(row);
    if (issue == null || _goesOnLater(owner)) return panel;
    final trail = ref.read(trailProvider.notifier);
    final Place was = (PlaceKind.page, page);
    final from = trail.of(owner, was).from;
    final beside = _besideChat(ref, owner, issue, shows: panel.pageShows);
    if (beside == null) return panel._withoutPage(from);
    trail.took(owner, was, next: beside.place);
    return panel._pageToIssue(beside);
  }

  /// [panel] without the issue it holds once its project reads another
  /// repository than it did, whose issue of that number is another (A493);
  /// else as it is.
  SidePanel _itsIssue(SidePanel panel) {
    final issue = panel.issue;
    if (issue == null) return panel;
    final project = ref
        .read(projectsProvider)
        .value
        ?.where((each) => each.id == issue.project)
        .firstOrNull;
    return project == null || project.gitHub?.toLowerCase() == issue.repository
        ? panel
        : panel._withoutIssue();
  }

  /// What stood in the field of each question drawn alone, as it first was
  /// ([drawnAlone]): what differs since, you did there.
  final _fieldsAt = <DecisionId, DecisionField>{};

  /// The questions that stay alone, as their page came once you had begun
  /// there.
  final _stayAlone = <DecisionId>{};

  /// The questions that a call opened alone, which go to their page at the
  /// first that waits for you ([_calledTo]).
  final _called = <DecisionId>{};

  /// The pages that a call opened while the phone showed your decisions as it
  /// kept them (A619), by the panel each opened in: the question it's of, what
  /// the page opened at, and what stood in the question's field ([_choose]).
  final _calledOn =
      <
        Object?,
        ({
          DecisionId question,
          PageId page,
          PageShows shows,
          DecisionField field,
        })
      >{};

  /// A call of [question] opened [page] at [shows] in [owner]'s panel.
  void _calls(
    Object? owner,
    DecisionId question,
    PageId page,
    PageShows shows,
  ) {
    if (ref.read(serverToldProvider(KeptList.decisions))) return;
    _calledOn[owner] = (
      question: question,
      page: page,
      shows: shows,
      field: ref.read(decisionFieldProvider(question)),
    );
  }

  /// Once your PC told your decisions, takes each page that a call opened
  /// before it did to the first of its questions that waits for you
  /// ([_calledTo]; A674). It never moves under your finger: not where you went
  /// on from what it opened at, or began there ([staysOn]).
  void _choose() {
    if (_calledOn.isEmpty ||
        !ref.read(serverToldProvider(KeptList.decisions))) {
      return;
    }
    final called = {..._calledOn};
    _calledOn.clear();
    for (final MapEntry(key: owner, value: (:question, :page, :shows, :field))
        in called.entries) {
      final panel = state[owner];
      final to = _calledTo(ref.read, question);
      if (panel == null ||
          to == shows ||
          ref.read(decisionFieldProvider(question)) != field ||
          ref.read(keysPlaceProvider).tappedIn(decisionDraft(question))) {
        continue;
      }
      if (panel.pageShown == page && panel.pageShows == shows) {
        _put(owner, panel._opening(page, shows: to));
      } else if (panel.reviewPageShown == page &&
          panel.code.reviewShows == shows) {
        _put(
          owner,
          panel._showing(code: panel.code._reviewing(page, shows: to)),
        );
      }
    }
  }

  /// Whether a call opened [page], which goes to one of its questions once your
  /// PC says which waits.
  bool goesOn(PageId page) =>
      _calledOn.values.any((called) => called.page == page);

  /// [page] stays where you are, whatever your PC then says of the call that
  /// opened it: you began a note there, or opened its list or the page anew.
  void staysOn(PageId page) =>
      _calledOn.removeWhere((_, called) => called.page == page);

  /// [question] opens alone, no page of its known; by a call when [called].
  void _opensAlone(DecisionId question, {required bool called}) {
    called ? _called.add(question) : _called.remove(question);
    _stayAlone.remove(question);
    _fieldsAt.remove(question);
  }

  /// [question] is drawn alone, for you to answer and write there.
  void drawnAlone(DecisionId question) =>
      _fieldsAt[question] ??= ref.read(decisionFieldProvider(question));

  /// Whether [question] stays alone, though its page is known: you had begun
  /// there as it came.
  bool staysAlone(DecisionId question) => _stayAlone.contains(question);

  /// [panel] with the question it shows alone on its page, once the lists
  /// say it was asked on one ([askedOn]; A628), its way back the
  /// question's own. It never moves under your finger: with an answer or a
  /// note begun there, it stays alone from then on, its page one press away,
  /// by its head ([DecisionHead]).
  SidePanel _onItsPage(Object? owner, SidePanel panel) {
    final question = panel.decisionShown;
    if (question == null || panel.page != PanelPage.decision) return panel;
    final page = askedOn(ref.read, question).page;
    if (page == null || _stayAlone.contains(question)) return panel;
    if (_begunIn(question)) {
      _stayAlone.add(question);
      return panel;
    }
    ref
        .read(trailProvider.notifier)
        .took(
          owner,
          (PlaceKind.decision, question),
          next: (PlaceKind.page, page),
        );
    final PageShows shows;
    if (_called.contains(question)) {
      shows = _calledTo(ref.read, question);
      _calls(owner, question, page, shows);
    } else {
      shows = PageQuestionShows(question);
    }
    return panel._showing(decision: null)._opening(page, shows: shows);
  }

  /// Whether you began to answer [question] or to write there since it was
  /// drawn alone: a pick, a word or a picture, or its box tapped.
  bool _begunIn(DecisionId question) => switch (_fieldsAt[question]) {
    final was? =>
      ref.read(decisionFieldProvider(question)) != was ||
          ref.read(keysPlaceProvider).tappedIn(decisionDraft(question)),
    null => false,
  };

  /// Puts away the new page asked for alone in [owner]'s panel, shown or
  /// not, for what it was asked over ([LiveNewPage.close]).
  void putNewPageAway(Object? owner) {
    final panel = state[owner];
    if (panel?.newPageOf case final chat?) {
      final Place asked = (PlaceKind.newPage, chat);
      _put(
        owner,
        panel!.thingShown == asked
            ? panel.backTo(
                ref.read(trailProvider.notifier).of(owner, asked).from,
              )
            : panel._showing(webFrom: null),
      );
    }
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
          ? panel.closed
          : panel._withoutTerminals(),
    );
  }

  /// Lets go of what [chat]'s agent runs in the background in [owner]'s panel,
  /// the last of it ended, as [dropTerminals] does of its terminals.
  /// A run you opened of it stays, as it can be read once it ended (A766).
  void dropBackground(Object? owner, ChatId chat) {
    final panel = state[owner];
    final held = panel?.background;
    if (panel == null || held?.of != chat || held!.shown != null) return;
    _put(
      owner,
      panel.shows == PanelKind.background
          ? panel.closed
          : panel._showing(background: null),
    );
  }

  /// Keeps the commands of [chat]'s that stand [unfolded] as [owner]'s panel
  /// first lists them, as the panel's own: one that ran alone stays unfolded as
  /// others start, and one left alone later stays as it was (A810). The list has
  /// brought the one it came for ([BackgroundHeld.brings]).
  void settleCommands(Object? owner, ChatId chat, List<String> unfolded) {
    final panel = state[owner];
    final held = panel?.background;
    if (panel == null || held?.of != chat) return;
    if (held!.unfolded != null && held.brings == null) return;
    _put(owner, panel._showing(background: held.unfolding(unfolded)));
  }

  /// Unfolds the command [id] of [chat]'s where [owner]'s panel lists it, or
  /// folds it (A810).
  void turnCommand(Object? owner, ChatId chat, String id) {
    final panel = state[owner];
    final held = panel?.background;
    if (panel == null || held?.of != chat) return;
    final unfolded = held!.unfolded ?? const <String>[];
    _put(
      owner,
      panel._showing(
        background: held.unfolding([
          for (final each in unfolded)
            if (each != id) each,
          if (!unfolded.contains(id)) id,
        ]),
      ),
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
          ? panel.closed
          : panel._withoutRoutines(),
    );
  }

  /// Keeps the one of [chat]'s routines that [owner]'s panel shows opened,
  /// [name], or none for their list, as the panel's own: a chat with one
  /// alone opens it, and goes on showing it as another is set, which it goes
  /// back to their list from then ([listsRoutines]).
  void settleRoutine(Object? owner, ChatId chat, String? name) {
    final panel = state[owner];
    if (panel?.routines case (
      :final of,
      name: final was,
    ) when of == chat && was != name) {
      if (name != null) {
        ref.read(trailProvider.notifier).opened(owner, (
          PlaceKind.routine,
          name,
        ), Opened((PlaceKind.routines, chat)));
      }
      _put(
        owner,
        panel!._holdingRoutines(
          (of: chat, name: name),
          kind: panel.kind,
          expanded: panel.expanded,
          find: panel.find,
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

/// An issue as a page of it names it: its project, its number and the
/// repository it's of, as `owner/name` in lower case, null where nothing says.
typedef _Issue = ({ProjectId project, int issue, String? repository});

/// The issue [page] is of; null for a file's page and a review's.
_Issue? _issueOf(AgentPage page) => switch (page.issue) {
  final issue? => (
    project: page.project,
    issue: issue,
    repository: page.repository,
  ),
  null => null,
};

/// Issue [of] as [owner]'s panel ([panelOwnerProvider]) holds it, beside its
/// chat, at the thread of the note [shows] names (A752; github.md, *An issue,
/// opened*), or, opened [from] what a project's view's panel holds, as a pull
/// request's review, in that one's place (A770). Null where none holds it:
/// with no chat to stand beside, nor anything of the panel's to stand in place
/// of, in the phone's frame, whose issue is a screen, for a project not read
/// yet, and for an issue of another repository than its project reads now
/// ([_openIssueOver]). Where it's the one [shown] there already, its talk stands
/// where it does.
IssueHeld? _besideChat(
  Ref ref,
  Object? owner,
  _Issue of, {
  required PageShows shows,
  Place? from,
  IssueHeld? shown,
}) {
  final beside = owner is ChatId || from != null && from != areaOf(owner);
  if (!beside || ref.read(phoneFrameProvider).stands) return null;
  final project = ref
      .read(projectsProvider)
      .value
      ?.where((each) => each.id == of.project)
      .firstOrNull;
  final reads = project?.gitHub?.toLowerCase();
  if (project == null || (of.repository ?? reads) != reads) return null;
  return IssueHeld.at(
    of.project,
    of.issue,
    repository: reads,
    shows: shows is PageNoteShows ? shows : const PageList(),
    stood: switch (shown) {
      IssueHeld(:final project, :final number, :final opened)
          when project == of.project && number == of.issue =>
        opened.stood,
      _ => null,
    },
  );
}

/// Opens [of] in its project's Issues, where no panel holds it beside a chat
/// ([_besideChat]), whoever asks for it (A751; github.md, *An issue, opened*):
/// at the thread of the note [shows] names, or at your place. Opened over a
/// chat, by [owner]'s panel ([panelOwnerProvider]), ‹ goes
/// back to the chat, the rail as it was; on the phone it's a screen right over
/// what showed, which Back goes back to.
///
/// An issue of another repository than the project reads now opens on GitHub:
/// the project's issue of that number is another one.
void _openIssueOver(
  Ref ref,
  Object? owner,
  _Issue of, {
  required PageShows shows,
}) {
  final (:project, issue: number, :repository) = of;
  final reads = ref
      .read(projectsProvider)
      .value
      ?.where((each) => each.id == project)
      .firstOrNull;
  if (reads == null) return;
  if (repository != null && reads.gitHub?.toLowerCase() != repository) {
    unawaited(
      ref.read(launchLinkProvider)(
        Uri.https('github.com', '/$repository/issues/$number'),
        mode: LaunchMode.externalApplication,
      ),
    );
    return;
  }
  final card = switch (owner) {
    final ChatId chat => (chat: chat, rail: ref.read(railProvider)),
    _ => null,
  };
  // One stands in its list's place, whose words name this one: ‹ goes back to
  // it, in its own project's view, whichever this one is of (A770).
  final standing = issueInPlace(ref.read, owner);
  final here = standing?.project == project ? standing!.issue : null;
  final held = ref.read(issueOpenedProvider(project));
  // As it stands now, before it goes to this one's project.
  final rail = ref.read(railProvider);
  ref.opening(() {
    if (here == null) {
      ref
          .read(railProvider.notifier)
          .openProjectPage(project, ProjectPage.issues);
    }
    ref
        .read(issueOpenedProvider(project).notifier)
        .open(
          number,
          from: here?.from ?? ProjectPage.issues,
          card: card,
          words: standing == null || here != null
              ? null
              : (
                  project: standing.project,
                  number: standing.issue.number,
                  rail: rail,
                ),
          under: switch (here) {
            // Opened again, as on a note of its own, it goes back where it did.
            final here? when here.number == number => here.under,
            final here? => here,
            null => standing == null ? null : held,
          },
          stood: here?.number == number ? here!.stood : null,
          note: switch (shows) {
            PageNoteShows(:final note) => note,
            _ => null,
          },
        );
  }, straight: true);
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
  set _panel(SidePanel panel) =>
      ref.read(sidePanelsProvider.notifier)._put(_owner, panel);

  /// What the panel belongs to.
  Object? get _owner => ref.read(panelOwnerProvider);

  /// The panel as what you open in it finds it, in front of you: where Threads'
  /// lane has the window, it docks, the panel given the window in its place, as
  /// it stays whatever it goes to show (threads.md, *A lane on a wide window*).
  /// It's where the keys act from then on ([actedInProvider]).
  SidePanel _inFront() {
    ref.read(actedInProvider.notifier).acted(ActedIn.panel);
    return state._laneDocked(given: true);
  }

  /// [thing] opens in the panel [from] a place, which its ‹ and Escape go
  /// back to ([trailProvider]): from the chat area for null.
  void _opens(Place thing, Place? from) => ref
      .read(trailProvider.notifier)
      .opened(_owner, thing, Opened(from ?? areaOf(_owner)));

  /// Where [thing], which the panel holds, was opened from: the chat area for
  /// a chat's only routine, whose list opens it at once ([listsRoutines]).
  Place _from(Place thing) =>
      switch (ref.read(wayBackProvider((holder: _owner, thing: thing))).from) {
        (PlaceKind.routines, final ChatId chat)
            when !listsRoutines(ref.read(chatRoutinesProvider(chat)).value) =>
          areaOf(_owner),
        final from => from,
      };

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
  ///
  /// [called], a call opens it, which stands for its page's other questions
  /// too: the page opens at the first that waits for you ([_calledTo]).
  void open(
    DecisionId decision, {
    Place? from,
    bool atThread = false,
    bool called = false,
  }) => ref.opening(
    () => _show(
      decision,
      openPage,
      how: Opened(from ?? areaOf(_owner)),
      atThread: atThread,
      called: called,
    ),
  );

  /// Shows [decision] as [open] does, as the panel goes to it by itself,
  /// along with the chat you clicked for ([landOnCard]). A page's question
  /// brings its page ([bringPage]).
  void bring(DecisionId decision) =>
      _show(decision, bringPage, how: Opened(areaOf(_owner)));

  /// Shows [decision], open as [how] says, a page's question going to its
  /// page by [toPage], which goes back there in its place.
  void _show(
    DecisionId decision,
    void Function(PageId page, {PageShows shows, Place? from}) toPage, {
    required Opened how,
    bool atThread = false,
    bool called = false,
  }) {
    if (atThread) {
      ref.read(footAsksProvider.notifier).ask(decisionThread(decision));
    }
    final panels = ref.read(sidePanelsProvider.notifier);
    if (askedOn(ref.read, decision).page case final page?) {
      final shows = called
          ? _calledTo(ref.read, decision)
          : PageQuestionShows(decision);
      toPage(page, shows: shows, from: how.from);
      if (called) panels._calls(_owner, decision, page, shows);
      return;
    }
    panels._opensAlone(decision, called: called);
    ref.read(trailProvider.notifier).opened(_owner, (
      PlaceKind.decision,
      decision,
    ), how);
    final state = _inFront();
    _panel = SidePanel(
      decision: decision,
      expanded: state.expanded,
      thread: atThread || state.thread,
      seenAtOpen: decision == state.decision
          ? state.seenAtOpen
          : ref
                .read(decisionsProvider)
                .value
                ?.where((each) => each.id == decision)
                .firstOrNull
                ?.seenVersion,
      agentPage: state.agentPage,
      pageShows: state.pageShows,
      pageGoes: state.pageGoes,
      pageThreads: state.pageThreads,
      pagesOf: state.pagesOf,
      webPage: state.webPage,
      webFrom: state.webFrom,
      threadsOf: state.threadsOf,
      threadShows: state.threadShows,
      threadsOpen: state._openInLane,
      lane: state.lane,
      over: state.over,
      code: state.code,
      terminalsOf: state.terminalsOf,
      background: state.background,
      routines: state.routines,
      issue: state.issue,
    );
  }

  /// The questions of [page] on you but [answered].
  List<Decision> _leftOnPage(PageId page, Decision answered) => [
    for (final question in ref.read(pageQuestionsProvider(page)))
      if (question.onYou && question.id != answered.id) question,
  ];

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
  /// [url] once none is (L105). Escape goes back to the [place] whose words
  /// or list it was opened from; with none, as a tab of the head's own or a
  /// new page's, to where what it takes the place of there would.
  void openWeb(Uri url, {ChatId? from, Place? place}) => ref.opening(() {
    final head = state.shows == PanelKind.pages ? state.thingShown : null;
    _opens((
      PlaceKind.site,
      from,
    ), place ?? (head == null ? null : _from(head)));
    _web(url, from, keepsPage: true);
  });

  /// Asks for a new page in [chat] alone under Pages ([SidePanel.newPageOf]),
  /// in place of what it held, as a web page opens, its field in the
  /// panel's head with none of the chat's live pages under it (live.md, *A
  /// new page*; [LiveNewPage.ask]). Closing it goes back to what the panel
  /// showed, or closes it.
  void askNewPage(ChatId chat) => ref.opening(() {
    _opens((PlaceKind.newPage, chat), state.placeShown);
    _web(null, chat, keepsPage: false);
  });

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

  /// Shows [owner]'s panel as [panel] again, as the phone's Back does
  /// ([PhoneLine.back]).
  void giveBack(Object? owner, SidePanel panel) =>
      ref.read(sidePanelsProvider.notifier)._put(owner, panel);

  /// Pages holding the web page at [url] from [from], beside the page of
  /// Ruddr's it holds when it [keepsPage]; or, with no [url], a new page
  /// asked for alone in [from], what Decisions and Threads hold kept.
  void _web(Uri? url, ChatId? from, {required bool keepsPage}) {
    final state = _inFront();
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
            threadsOpen: state._openInLane,
            lane: state.lane,
            over: state.over,
            code: state.code,
            terminalsOf: state.terminalsOf,
            background: state.background,
            routines: state.routines,
            issue: state.issue,
          );
  }

  /// Keeps [url] as where the web page it holds is, as its own links took
  /// it, for Reopen to hand over.
  void webAt(Uri url) {
    if (state.webPage == null || state.webPage == url) return;
    _panel = state._showing(webPage: url);
  }

  /// Opens page [page] under Pages (decisions.md, *The file*),
  /// docked beside the chat unless the panel has the window already, what
  /// [shows] names open beside it, and the page going to its element when
  /// that is a note or a question. It goes back to where it was opened
  /// [from], the chat area under the panel unless given ([trailProvider]).
  ///
  /// It's your click on the page, or on what names it, so on a Linux that
  /// has the app draw no pages it opens in your browser too ([_clicked]);
  /// where the panel goes by itself, it's [bringPage].
  ///
  /// An issue's opens its issue ([openIssue]), as a review's its review; while
  /// nothing says yet which it is, its place shows the app's waiting face, and
  /// becomes what its row says ([pageNamedProvider]).
  void openPage(
    PageId page, {
    PageShows shows = const PageList(),
    Place? from,
  }) {
    if (_opensIssue(page, shows: shows, from: from)) return;
    ref.opening(() => _clicked(page, shows: shows, from: from));
  }

  /// Shows page [page] as [openPage] does, as the panel goes to it by itself
  /// ([bring]): it opens in no browser, and where the app draws none, its
  /// place offers to ([PagesElsewhere]; A491).
  void bringPage(
    PageId page, {
    PageShows shows = const PageList(),
    Place? from,
  }) {
    if (_opensIssue(page, shows: shows, from: from)) return;
    _openPage(page, shows: shows, from: from);
  }

  /// Opens project [project]'s issue [number], one way in for its card, your
  /// note's line, an answer's chip and a link (A751): beside the chat, docked
  /// unless the panel has the window already ([_besideChat]; A752), at the
  /// thread of the note [shows] names, or at your place. It goes back to where
  /// it was opened [from], as a page does ([openPage]), one opened from another
  /// issue's words to that issue, which stands under it ([IssueHeld.under]). On
  /// the phone, and with
  /// no chat to stand beside, it opens over what shows ([_openIssueOver]).
  void openIssue(
    ProjectId project,
    int number, {
    String? repository,
    PageShows shows = const PageList(),
    Place? from,
  }) => _goesToIssue(
    (project: project, issue: number, repository: repository),
    shows: shows,
    from: from,
  );

  void _goesToIssue(_Issue of, {required PageShows shows, Place? from}) {
    final beside = _besideChat(
      ref,
      _owner,
      of,
      shows: shows,
      from: from,
      shown: state.issueShown,
    );
    if (beside == null) return _openIssueOver(ref, _owner, of, shows: shows);
    ref.opening(() {
      final under = state.issue;
      final words = under != null && from == under.place;
      if (words) {
        ref
            .read(trailProvider.notifier)
            .fronts(_owner, beside.place, Opened(from!));
      } else {
        _opens(beside.place, from);
      }
      _panel = _inFront()._showing(
        kind: PanelKind.issue,
        issue: words ? beside.over(under) : beside,
      );
    });
  }

  /// Opens the issue page [page] is of, and says whether it's one's: its row
  /// says so, wherever it was opened from.
  bool _opensIssue(PageId page, {required PageShows shows, Place? from}) {
    final row = ref.read(agentPageProvider(page));
    final issue = row == null ? null : _issueOf(row);
    if (issue == null) return false;
    _goesToIssue(issue, shows: shows, from: from);
    return true;
  }

  /// Lists [chat]'s pages under Pages, docked beside the chat, in place of
  /// the page it held (design page 9, *The chat's pages*, How it behaves
  /// 1).
  void listPages(ChatId chat) =>
      ref.opening(() => _panel = _inFront()._listing(chat, expanded: false));

  /// Lists [chat]'s decisions under Decisions, in place of the decision it
  /// held (navigation.md, *A door is its list*).
  void listDecisions(ChatId chat) =>
      ref.opening(() => _panel = _inFront()._listingDecisions(chat));

  /// Goes through [kind]'s door in [chat]'s header (navigation.md, *A door
  /// is its list, with your place kept*): from the other kind, back to where
  /// you were in it, unless that has ended, as a decision that settled, a
  /// page that went, or a page's question that settled or note that was
  /// resolved, else to its list; within it, or with the panel closed, to
  /// its list; and with that in front already ([_atHome]), it closes the panel
  /// as ✕ does, or Threads' lane alone (A793).
  void door(ChatId chat, PanelKind kind) {
    final shown = state;
    final within = kind == PanelKind.threads
        ? shown.threadsShown == chat
        : shown.open && !shown._laneCovers && shown.shows == kind;
    if (within && _atHome(chat, kind)) {
      return kind == PanelKind.threads && shown.laneOpen
          ? closeLane()
          : close();
    }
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
          PanelKind.code => shown.hasCode,
          PanelKind.terminals => shown.terminalsOf == chat,
          PanelKind.routines => shown.routines?.of == chat,
          PanelKind.background => shown.background?.of == chat,
          PanelKind.issue || PanelKind.find => false,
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
      case PanelKind.background:
        showBackground(chat);
      // It has no door.
      case PanelKind.issue:
        break;
      case PanelKind.find:
        openFind(chat);
    }
  }

  /// Whether what [kind], which shows, has in front is what its door opens on in
  /// [chat], beside the chat: its list, whichever card is open in it, its
  /// terminals, or its only routine. Never on the phone, where a door opens its
  /// screen or its sheet each time, whatever the panel holds from before.
  bool _atHome(ChatId chat, PanelKind kind) =>
      !ref.read(phoneFrameProvider).stands &&
      !state.fillsWindow &&
      switch (kind) {
        PanelKind.threads => switch (state.threadShows) {
          ThreadFocus(:final panel) => !panel,
          ThreadList() || ThreadReply() => true,
        },
        PanelKind.routines when state.thingShown != null => !listsRoutines(
          ref.read(chatRoutinesProvider(chat)).value,
        ),
        _ => state.thingShown == null,
      };

  /// Shows [chat]'s routines under Routines, docked beside the chat, the one
  /// named [name] opened when given, as its line in the thread opens it;
  /// else what its door opens on, its list, or its only one (routines.md,
  /// *In its chat*).
  void showRoutines(ChatId chat, {String? name}) {
    if (name != null) _opens((PlaceKind.routine, name), null);
    _panel = _inFront()._routining(chat, name);
  }

  /// Opens the routine named [name] of those Routines lists, the panel as
  /// wide as it is.
  void openRoutine(String name) {
    if (state.routines case (:final of, name: _)) {
      _opens((PlaceKind.routine, name), (PlaceKind.routines, of));
      _panel = state._routining(of, name, stays: true);
    }
  }

  /// Opens [chat]'s Find over what the panel holds, docked so that the chat
  /// shows beside it, the cursor in its words, all of them selected; one open
  /// already takes the cursor again (A550). On the phone it's a screen of its
  /// own, over the chat.
  void openFind(ChatId chat) {
    ref.opening(
      () => _panel = state._laneDocked()._finding(
        FindHeld(chat, hadWindow: state.hasWindow),
        expanded: state.findShown == chat && state.expanded,
      ),
    );
    ref.read(actedInProvider.notifier).acted(ActedIn.chat);
    ref.read(chatFindProvider(chat).notifier).ask();
  }

  /// Opens [chat] at [to], the newest message in it that a Find among your
  /// chats found for [words], with its own Find beside it on them, or, on
  /// the phone, in its bar, Back going back to that Find (A630).
  void openFoundIn(ChatId chat, String words, FoundItem to) {
    ref.opening(() {
      ref.read(openChatIdProvider.notifier).open(chat);
      final Object? owner = chat;
      final held = ref.read(sidePanelsProvider)[owner] ?? const SidePanel();
      _panel = held._laneDocked()._finding(
        FindHeld(
          chat,
          inChat: ref.read(phoneFrameProvider).stands,
          hadWindow: held.hasWindow,
        ),
        expanded: false,
      );
    }, thread: chat);
    ref.read(actedInProvider.notifier).acted(ActedIn.chat);
    ref.read(chatFindProvider(chat).notifier).lookAt(words, to);
  }

  /// Shows the chat of the Find the panel holds, at the [at]th it found: the
  /// panel docked beside it, or, on the phone, the chat over Find's screen
  /// ([FindHeld.inChat]), for Back to go back to its list.
  void goToFound(int at) {
    final find = state.find;
    if (find == null) return;
    if (ref.read(phoneFrameProvider).stands) {
      ref.opening(
        () => _panel = state._finding(
          find.showing(inChat: true),
          expanded: false,
        ),
      );
    } else if (state.expanded) {
      _panel = state._finding(find, expanded: false);
    }
    ref.read(chatFindProvider(find.of).notifier).go(at);
  }

  /// Goes to the one Find found [by] after the one you're on, or before it,
  /// as ↓ and ↑ do ([goToFound]).
  void stepFound(int by) {
    final find = state.find;
    if (find == null) return;
    final at = ref.read(chatFindProvider(find.of).notifier).stepped(by);
    if (at != null) goToFound(at);
  }

  /// Leaves you at the one you're on, or the newest found, as Enter does:
  /// the keys in the chat's box, and Find open beside it.
  void stayAtFound() {
    final find = state.find;
    if (find == null) return;
    if (ref.read(chatFindProvider(find.of)).on == null) stepFound(1);
    if (ref.read(chatFindProvider(find.of)).on == null) return;
    ref.read(chatFindProvider(find.of).notifier).stay();
    ref.read(typeInProvider.notifier).ask(find.of);
  }

  /// To the list of Find from the chat at one it found, on the phone, the
  /// cursor in its words: back to it, or, in a chat that a Find among your
  /// chats opened there (A630), over it.
  void backToFound() {
    final find = state.find;
    if (find == null || !find.inChat) return;
    final list = (PlaceKind.find, find.of);
    if (!ref.backOnPhone(to: list)) return openFind(find.of);
    ref.read(chatFindProvider(find.of).notifier).ask();
  }

  /// Closes Find, the panel giving back what it held under it: the chat goes
  /// back to where you were reading when [back], as Escape has it, and stays
  /// where it is otherwise.
  void closeFind({bool back = false}) {
    final find = state.find;
    if (find == null) return;
    if (back) ref.read(chatFindProvider(find.of).notifier).goBack();
    _panel = state.underFind;
  }

  /// Shows [chat]'s terminals under Terminals, the tab you left showing
  /// ([shownTerminalsProvider]), docked beside the chat (A257; terminal.md,
  /// *A chat's own terminals*).
  void showTerminals(ChatId chat) => _panel = _inFront()._terminals(chat);

  /// Lists what [chat]'s agent runs beside its turn under In the background,
  /// docked beside the chat (A765).
  void showBackground(ChatId chat) => _panel = _inFront()._showing(
    expanded: false,
    kind: PanelKind.background,
    background: BackgroundHeld(chat),
  );

  /// Goes through the door of what [chat]'s agent runs beside its turn, as [door]
  /// does, by a line that names the [command] of that id alone, or none: its list
  /// then shows with that one unfolded, in sight (A810).
  void backgroundDoor(ChatId chat, {String? command}) {
    door(chat, PanelKind.background);
    if (command == null || state.backgroundShown != chat) return;
    _panel = state._showing(background: state.background!.bringing(command));
  }

  /// Opens the run of [chat]'s subagent [id] under In the background (A766):
  /// [from] the list or another's run there, the panel as wide as it is, else
  /// beside the chat, from its thread. On the phone it takes the screen.
  void openRun(ChatId chat, String id, {Place? from}) => ref.opening(() {
    final panel = _inFront();
    final within = from != null && from == state.placeShown;
    final held = panel.background;
    final next = (held?.of == chat ? held! : BackgroundHeld(chat)).opening(
      id,
      from: within ? from : null,
    );
    _opens(next.shown!, within ? from : null);
    _panel = panel._showing(
      expanded: within ? null : false,
      kind: PanelKind.background,
      background: next,
    );
  });

  /// Shows [chat]'s code under Code, its work or its files as you left
  /// them, or the one of them that [shows] says, docked beside the chat, in place
  /// of the review it held (A156).
  void listCode(ChatId chat, {CodeShows? shows}) => ref.opening(
    () => _panel = _inFront()._showing(
      kind: PanelKind.code,
      expanded: false,
      code: state.code._listing(chat)._with(shows: shows),
    ),
  );

  /// Opens [file], which a name in words said in chat [said] named (A529),
  /// beside the chat open, or beside [said] where a project's view is, in
  /// its Code door, over what the door holds: at [line], the first of those
  /// the name gives, the cursor on it, the panel docked. Its ‹ and Escape
  /// go back to what the panel showed ([wayBackProvider]), as wide as it was,
  /// but for a name of the file in front of you, which only goes to its lines.
  /// The chat's Find over the panel closes, as when anything else shows, so
  /// what it stood over is what the panel showed. A heading's line, [asPage],
  /// is gone to on the file's page ([FilesPlaces.openNamed]).
  void openNamed(ChatId said, FileIn file, {int? line, bool asPage = false}) {
    final chat = switch (_owner) {
      final ChatId open => open,
      _ => said,
    };
    final under = state.underFind;
    final shown = under.namedShown;
    final front = shown == null ? null : ref.read(filesFrontProvider(shown));
    final over = front == null ? null : ref.read(filesPlaceProvider(front));
    void go(FilesOf files) => ref
        .read(filesPlaceProvider(files).notifier)
        .openNamed(file, line: line, from: over, asPage: asPage);
    final here =
        shown != null && shown.project == file.project && over!.shows(file);
    if (here && state.find == null && !state._laneCovers) return go(front!);
    ref.opening(() {
      final files = here ? shown : _filesNaming(file, chat);
      if (!here) {
        ref.read(trailProvider.notifier).fronts(
          _owner,
          (PlaceKind.file, files),
          Opened(
            under.placeShown ?? areaOf(_owner),
            expanded: under.open && under.expanded,
          ),
        );
      }
      go(here ? front! : files);
      _panel = _inFront()._showing(
        kind: PanelKind.code,
        expanded: false,
        code: state.code._fronting(files),
      );
    });
  }

  /// The Files that [file], named beside [chat], opens in: one open under what
  /// shows that shows it already, else one of its own. A Files stands at the
  /// file it shows, whichever it was opened at, so one a pick in its tree took
  /// to another stays there ([FilesOf.nth]).
  FilesOf _filesNaming(FileIn file, ChatId chat) {
    final open = state.code.named;
    FilesPlace place(FilesOf files) => ref.read(filesPlaceProvider(files));
    final under = open
        .where((each) => each.chat == chat && place(each).shows(file))
        .lastOrNull;
    if (under != null) return under;
    for (var nth = 0; ; nth++) {
      final next = FilesOf.named(file, chat: chat, nth: nth);
      final free = place(next).file == null || place(next).shows(file);
      if (free && !open.contains(next)) return next;
    }
  }

  /// Shows [shows] of the chat's code Code holds: its work or its files.
  void showCode(CodeShows shows) {
    if (state.codeShown case final chat?) {
      _panel = state._showing(
        code: state.code._listing(chat)._with(shows: shows),
      );
    }
  }

  /// Opens review [review] under Code, what [shows] names beside it, as a
  /// page's shows beside it, docked beside the chat unless the panel has
  /// the window already (A156): a review is never a page. It goes back to
  /// where it was opened [from], as a page does ([openPage]). A note it names
  /// is your pick of its thread, whose card opens ([reviewCardProvider];
  /// A213), [alone] in the code's place for one on a PR's review itself that
  /// its row in Threads picked ([ReviewThreadCard.alone]).
  void openReview(
    PageId review, {
    PageShows shows = const PageList(),
    bool alone = false,
    Place? from,
  }) {
    ref.read(sidePanelsProvider.notifier).staysOn(review);
    ref.opening(() {
      _opens((PlaceKind.page, review), from);
      _panel = _inFront()._showing(
        kind: PanelKind.code,
        code: state.code._reviewing(review, shows: shows),
      );
    });
    if (shows case PageNoteShows(:final note)) {
      ref
          .read(reviewCardProvider(review).notifier)
          .open(ReviewThreadCard(note, alone: alone));
    }
  }

  /// Shows [shows] beside the issue the panel holds, [issue], its threads in
  /// its margin while [threads], as its view asks; nothing once it holds
  /// another.
  void showOnIssue(IssueHeld issue, PageShows shows, {required bool threads}) {
    final held = state.issue;
    if (held?.place != issue.place) return;
    _panel = state._showing(issue: held!.showing(shows, threads: threads));
  }

  /// Closes the card open in the review the panel holds, as the review
  /// goes from it (A213; review.md, *The thread you're in holds still*:
  /// closing the review takes you out of its thread).
  void _closeReviewCard() {
    if (state.code.review case final review?) {
      ref.read(reviewCardProvider(review).notifier).close();
    }
  }

  /// Whether page [page] is a review, as the pages' list holds its row.
  bool _isReview(PageId page) =>
      ref.read(agentPageProvider(page))?.review ?? false;

  /// Gives what Code shows the window in the project's Code (A156; review.md,
  /// *Round 4*: "Expand gives the review the window in the project's
  /// Code"): the review, its ‹ docking it beside the chat it came from; else
  /// Code's Work or its Files, as the door showed the chat's, its Files on
  /// the chat's worktree, or on the file a name opened, in the Code of the
  /// project that holds it (A529). The chat's door keeps its
  /// place for when you come back. Whether its chat had a project to go
  /// to.
  ///
  /// The review given the window is the one that stood in the door, its
  /// picks of where it goes counted on, as Collapse counts them back
  /// ([collapse]): nothing it showed is asked for again, so it goes to
  /// nothing it went to before (A353).
  bool _codeGivenWindow() {
    // Read before the project opens, whose own panel is the state after it.
    final held = state.code;
    final named = state.namedShown;
    final review = state.reviewPageShown;
    final chat = switch (_owner) {
      final ChatId chat => chat,
      _ => named?.chat,
    };
    final project = chat == null
        ? null
        : _projectCodeOf(chat, holding: named?.project);
    if (project == null) return false;
    if (review == null) {
      final shows = named == null ? held.shows : CodeShows.files;
      if (shows == CodeShows.files) {
        _filesGivenWindow(
          named ?? FilesOf(project, chat: chat),
          worksIn: chat!,
        );
      }
      ref.read(codeShowsProvider(project).notifier).show(shows);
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

  /// Opens the project of chat [chat], or the one [holding] what it shows,
  /// at its Code, as Expand does, and gives its project; null where it has
  /// none to go to.
  ProjectId? _projectCodeOf(ChatId chat, {ProjectId? holding}) {
    final project =
        holding ??
        ref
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

  /// Opens [file], which a link on a page of project [file]'s review leads to
  /// (A706): as a name in chat [chat]'s words does ([openNamed]), or, of a review
  /// of no chat's, in the project's own Files; at [line], its heading's on its
  /// page, none for its start.
  void openLinkedFile(ChatId? chat, FileIn file, {int? line}) {
    if (chat != null) return openNamed(chat, file, line: line, asPage: true);
    ref.opening(() {
      final opened = ref
          .read(railProvider.notifier)
          .openProjectPage(file.project, ProjectPage.code);
      if (!opened) return;
      ref
          .read(filesPlaceProvider(FilesOf(file.project)).notifier)
          .openNamed(file, line: line, asPage: true);
      ref.read(codeShowsProvider(file.project).notifier).show(CodeShows.files);
    }, straight: true);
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
    final places = ref.read(filesPlaceProvider(FilesOf(project)).notifier);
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

  /// The project's Files take what [door]'s, chat [worksIn]'s Code door's,
  /// show, as Expand gives them the window (A156; shell.md, *Expand the
  /// panel*: the same content, given the window): the worktree the chat
  /// works in, read as the door reads it once the worktrees are, its file,
  /// its folders and its line, the code standing at the one you read (A641).
  /// A Markdown file read as its page, a thread's card focused, goes to that
  /// thread's block (A301's answer 2): the window wraps its words anew, so
  /// how far down it was says nothing there.
  void _filesGivenWindow(FilesOf door, {required ChatId worksIn}) {
    final front = ref.read(filesFrontProvider(door));
    final place = ref.read(filesPlaceProvider(front));
    final left = ref
        .read(filesLeftProvider(front))
        .at(place.file, ref.read(filesOpensProvider(front)));
    final toThread = place.focused != null && left?.line == null;
    ref
        .read(filesPlaceProvider(FilesOf(door.project)).notifier)
        .take(place, worksIn: worksIn, left: toThread ? null : left);
  }

  /// Shows chat [chat]'s threads, as a page's margin (threads.md).
  void listThreads(ChatId chat) =>
      ref.opening(() => _threads(chat, const ThreadList()));

  /// Shows what [shows] says of chat [chat]'s threads, in their lane where the
  /// window has room for it (threads.md, *A lane on a wide window*). They're
  /// where the keys act from then on ([actedInProvider]).
  void _threads(ChatId chat, ThreadShows shows) {
    ref.read(actedInProvider.notifier).acted(ActedIn.lane);
    _panel = state._threading(chat, shows, fits: ref.read(laneFitsProvider));
  }

  /// Shows [thread], chat [chat]'s, whole in its card, from its line in
  /// the chat, its head or a line in it; or, [panel], given the whole panel.
  void openThread(ChatId chat, ChatThreadId thread, {bool panel = false}) =>
      ref.opening(() => _threads(chat, ThreadFocus(thread, panel: panel)));

  /// Puts a new thread's card on top of chat [chat]'s threads, from its
  /// message [from], by its id: Reply in thread's, or Start a thread's on
  /// the [words] you selected in it (docs.md, *A note on words*).
  void replyInThread(ChatId chat, String from, {QuotedWords? words}) =>
      ref.opening(() => _threads(chat, ThreadReply(from, words: words)));

  /// Shows what [shows] says of the threads Threads holds.
  void showThreads(ThreadShows shows) {
    if (state.threadsOf case final chat?) _threads(chat, shows);
  }

  /// Folds the cards of [threads] alone, in a chat's Threads in the side
  /// panel: the one you're in, or others that stand open
  /// ([SidePanel.threadsOpen]).
  void foldThreads(Set<ChatThreadId> threads) {
    final chat = state.threadsOf;
    if (chat == null) return;
    if (state.threadShows case ThreadFocus(
      :final thread,
    ) when threads.contains(thread)) {
      _threads(chat, const ThreadList());
    }
    _panel = state._showing(threadsOpen: state.threadsOpen.difference(threads));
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

  /// Goes back from what the panel shows to where it was opened from
  /// ([trailProvider]; navigation.md, *‹ goes up one level*; A79, L175): the
  /// chat's list it was picked from, docked or with the window as the panel
  /// is, the thing whose words led to it, as it stood, or the chat area, the
  /// panel closing; or, for a unit's review its card in a chat's state
  /// opened over the project's Code, that chat. A list closes too.
  void _back() {
    final thing = state.thingShown;
    final from = thing == null ? areaOf(_owner) : _from(thing);
    final back = thing == null
        ? state.closed
        : _withoutPassed(thing).backTo(from);
    final wide =
        thing != null &&
        back.open &&
        ref.read(wayBackProvider((holder: _owner, thing: thing))).expanded;
    final next = wide ? back._showing(expanded: true) : back;
    if (next.code.review != state.code.review) _closeReviewCard();
    ref
        .read(actedInProvider.notifier)
        .acted(from.$1 == PlaceKind.threads ? ActedIn.lane : ActedIn.panel);
    _panel = next;
    if (from case (
      PlaceKind.chat,
      final ChatId chat,
    ) when from != areaOf(_owner)) {
      ref.read(openChatIdProvider.notifier).open(chat);
    }
  }

  /// The panel without the files names opened that [thing]'s ‹ goes past, as
  /// they show the one it does ([wayBackProvider]).
  SidePanel _withoutPassed(Place thing) {
    if (thing case (PlaceKind.file, final FilesOf files)) {
      FilesPlace placeOf(FilesOf files) =>
          ref.read(filesPlaceProvider(ref.read(filesFrontProvider(files))));
      final place = placeOf(files);
      return state._showing(
        code: state.code._with(
          named: [
            for (final each in state.code.named)
              if (each == files ||
                  each.project != files.project ||
                  !placeOf(each).showsSame(place))
                each,
          ],
        ),
      );
    }
    return state;
  }

  /// Leaves what the panel shows for where it came from, as its bar's ‹
  /// does from any depth (L115; the owner, 2026-11-14: "back and Esc are
  /// different"): a decision, its history or a version of it open or not, a
  /// page or a review, its margin, a thread, a question or a note being
  /// written in it open or not, or a routine, for where it was opened from
  /// ([_back]; L175, A522), what it holds going with it, a note's words kept
  /// by its box; and a list, the panel closing as ✕ closes it. On the phone,
  /// for the screen under it ([PhoneLine.back]), whatever it is, but for a
  /// thread.
  void leave() {
    final shown = state;
    if (!shown.open) return;
    if (shown.shows == PanelKind.threads && shown.threadShows is! ThreadList) {
      return showThreads(const ThreadList());
    }
    if (ref.backOnPhone()) return;
    // Find gives back what it stands over.
    if (shown.shows == PanelKind.find) return closeFind(back: true);
    _back();
  }

  /// What a bar's ‹ does: [leave], once the panel is back to its width
  /// ([_out]).
  void goBack() => _out(leave);

  /// Goes up one level from what the panel shows, as Escape does
  /// (navigation.md, *‹ goes up one level*; A79): a version to its history,
  /// the history to its decision, the expanded one's thread column no level
  /// of its own; on a page or a review, a question or a focused thread in
  /// the margin to its cards, and the cards to the page; and from any of
  /// them, once no step is left inside it, as ‹ goes, to where it was opened
  /// from ([_back]), or from a list to the chat, the panel closing as ✕
  /// closes it. Expanded, a step that would take away what it shows (the
  /// decision, the page, the thread given the whole panel or its card, a
  /// list) first brings the panel back to its width, keeping it, as its ‹
  /// does ([_out]; shell.md, *Expand the panel*; L167); a step inside it (a
  /// version, the history, the margin and what it focuses) stays expanded.
  void up() {
    final shown = state;
    if (!shown.open) return;
    switch (shown.shows) {
      case PanelKind.decisions
          when shown.decision != null && shown.page != PanelPage.decision:
        back();
      case PanelKind.code when shown.reviewPageShown != null:
        _upFrom(shown.code.reviewShows, threads: shown.code.reviewThreads);
      case PanelKind.pages when shown.pageShown != null:
        _upFrom(shown.pageShows, threads: shown.pageThreads);
      case PanelKind.issue:
        _upFromIssue(shown.issue!);
      // ‹ Threads and Escape go up one level: a thread given the whole
      // panel back into its card, a card back among the others
      // (threads.md).
      case PanelKind.threads:
        _upThreads(collapseOr, close);
      // Find gives back what it stands over, the chat where you were
      // reading.
      case PanelKind.find:
        collapseOr(() => closeFind(back: true));
      // A routine goes back to the list it was opened from as wide as it is, and
      // so does what a chat's agent runs, or to the run it was opened from.
      case PanelKind.routines || PanelKind.background
          when shown.thingShown != null &&
              const {
                PlaceKind.routines,
                PlaceKind.background,
                PlaceKind.subagent,
              }.contains(_from(shown.thingShown!).$1):
        _back();
      // A review on its way docks first, then is left (A132).
      case _:
        _out(_back);
    }
  }

  /// Takes a press of Escape for [side], the panel or Threads' lane, which
  /// goes up one level: with both open, for the one that has the window, else
  /// the chat's Find in the panel, or the one you last acted in, and in the
  /// chat, the one that stands there since last, which hears it first
  /// ([EscapeOrder]).
  void escape(ActedIn side) {
    final acted = ref.read(actedInProvider);
    final to = !state.open || !state.laneOpen
        ? side
        : state._laneCovers
        ? ActedIn.lane
        : state.whole || acted == ActedIn.chat && state.find != null
        ? ActedIn.panel
        : acted == ActedIn.chat
        ? side
        : acted;
    to == ActedIn.lane ? upInLane() : up();
  }

  /// Goes up one level in Threads' lane, as [up] does in the panel (threads.md,
  /// *A lane on a wide window*).
  void upInLane() => _upThreads(
    (go) => (state.laneShown?.expanded ?? false) ? collapseLane() : go(),
    closeLane,
  );

  /// [up] from what Threads shows: what goes calls [collapseOr] first, and
  /// from its list, [close].
  void _upThreads(
    void Function(VoidCallback go) collapseOr,
    VoidCallback close,
  ) => switch (state.threadShows) {
    ThreadFocus(:final thread, panel: true) => collapseOr(
      () => showThreads(ThreadFocus(thread)),
    ),
    ThreadFocus() ||
    ThreadReply() => collapseOr(() => showThreads(const ThreadList())),
    ThreadList() => collapseOr(close),
  };

  /// [up] from a page or a review showing [shows] beside it, its threads in
  /// the margin while [threads].
  void _upFrom(PageShows shows, {required bool threads}) =>
      switch (pageUpOf(shows, threads: threads)) {
        PageUp.toThreads => focusOnPage(const PageList()),
        PageUp.toPage => closePageThreads(),
        PageUp.leaves => _out(_back),
      };

  /// [up] from [issue], as from a page.
  void _upFromIssue(IssueHeld issue) =>
      switch (pageUpOf(issue.shows, threads: issue.threads)) {
        PageUp.toThreads => showOnIssue(issue, const PageList(), threads: true),
        PageUp.toPage => showOnIssue(issue, const PageList(), threads: false),
        PageUp.leaves => _out(_back),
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
      return openReview(
        review,
        shows: shows,
        alone: alone,
        from: _from((PlaceKind.page, review)),
      );
    }
    final page = state.agentPage;
    if (page == null) return;
    if (shows is PageList) {
      _panel = state._showing(pageShows: shows);
      return;
    }
    _panel = state._opening(page, shows: shows);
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
  void _clicked(PageId page, {required PageShows shows, Place? from}) {
    final stood =
        state.open &&
        state.shows == PanelKind.pages &&
        state.agentPage == page &&
        ref.read(pagesThereProvider).contains(page);
    _openPage(page, shows: shows, from: from);
    // One that nothing says what it is yet may be an issue's (A751).
    final named = ref.read(agentPageProvider(page)) != null;
    if (!stood && named && !_isReview(page)) {
      openPageElsewhere(ref.container, page);
    }
  }

  /// A review opens under Code, never as a page (A156).
  void _openPage(PageId page, {required PageShows shows, Place? from}) {
    if (_isReview(page)) return openReview(page, shows: shows, from: from);
    ref.read(sidePanelsProvider.notifier).staysOn(page);
    _opens((PlaceKind.page, page), from);
    _panel = _inFront()._opening(page, shows: shows);
  }

  /// Shows what [kind] holds, while it has something.
  void choose(PanelKind kind) => ref.opening(
    () => switch ((kind, state.threadsOf)) {
      (PanelKind.threads, final chat?) => _threads(chat, state.threadShows),
      _ => _panel = _inFront()._showing(kind: kind),
    },
  );

  /// Closes the panel, docked again for the next one it shows; Find alone
  /// while it shows, the chat staying where it took you ([closeFind]).
  /// Threads' lane beside it stays, and Threads that shares the panel for
  /// want of room gives it back to what it stood over.
  void close() {
    if (state.find != null) return closeFind();
    if (state.shows == PanelKind.threads && (state.lane?.waits ?? false)) {
      _panel = state._underThreads();
      return;
    }
    _closeReviewCard();
    _panel = state.closed;
  }

  /// Closes Threads' lane alone, what the panel holds staying as it is.
  void closeLane() {
    if (state.laneOpen) _panel = state._withoutThreads();
  }

  /// Gives Threads' lane the whole window.
  void expandLane() => _laneAs(const ThreadsLane(expanded: true));

  /// Docks Threads in its lane again.
  void collapseLane() => _laneAs(const ThreadsLane());

  void _laneAs(ThreadsLane lane) {
    if (!state.laneOpen) return;
    _panel = state._threadsAs(
      state.threadsOf,
      shows: state.threadShows,
      open: state.threadsOpen,
      lane: lane,
    );
  }

  /// Holds [chat]'s review under Code while the server opens it (A132,
  /// A156): its agent's face where it will stand, given the window when
  /// [expand] as it will open, over what Code held ([CodeHeld.reviewing]). It
  /// goes back to where it was opened [from], as the review will ([openPage]).
  /// [pull] is the number of the PR whose row asks, in [project], none for a
  /// chat's.
  /// Gives back the opening's read, keyed by the panel it was asked in, which a
  /// new one supersedes and closing ends: only the latest of a panel's lands
  /// ([reviewLands]).
  KeyedRead<Object?> reviewOnItsWay(
    ChatId? chat, {
    bool expand = false,
    int? pull,
    ProjectId? project,
    Place? from,
  }) {
    ref.opening(() {
      _opens((PlaceKind.reviewAsked, null), from);
      final state = _inFront();
      _panel = state._showing(
        kind: PanelKind.code,
        expanded: expand || state.expanded,
        code: state.code._with(
          reviewing: ReviewAsked(
            chat,
            pull: pull,
            project: project,
            at: ref.read(clockProvider).now(),
          ),
        ),
      );
    });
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
  /// its place, or a Back that left it. The review lands at [note]'s thread,
  /// when given, its card open, as [openReview] opens one there.
  bool reviewLands(KeyedRead<Object?> asked, {PageId? page, String? note}) {
    if (!asked.lands) return false;
    asked.end();
    final shown = ref.read(sidePanelsProvider)[asked.key] ?? const SidePanel();
    if (page != null) {
      // Its steps go on from the click, and its list from the key you pressed.
      if (shown.code.reviewing case ReviewAsked(
        pull: _?,
        :final at,
        :final picked,
      )) {
        ref.read(reviewAskedAtProvider)[page] = at;
        if (picked.value case final key?) {
          ref.read(reviewPlaceProvider(page).notifier).pick(key);
        }
      }
      ref
          .read(trailProvider.notifier)
          .took(
            asked.key,
            (PlaceKind.reviewAsked, null),
            next: (PlaceKind.page, page),
          );
    }
    final landed = switch (page) {
      final page? => shown._showing(
        code: shown.code._reviewing(
          page,
          shows: note == null ? const PageList() : PageNoteShows(note),
          asked: shown.code.reviewing,
        ),
      ),
      null => shown._showing(code: shown.code._with(reviewing: null)),
    };
    ref
        .read(sidePanelsProvider.notifier)
        ._put(asked.key, landed.open ? landed : landed.closed);
    if (page != null && note != null) {
      ref.read(reviewCardProvider(page).notifier).open(ReviewThreadCard(note));
    }
    return true;
  }

  /// Gives the panel the whole window; a chat's Code gives what it shows
  /// the window in the project's Code instead ([_codeGivenWindow]).
  void expand() {
    if (!state.open) return;
    if (state.shows == PanelKind.code && _codeGivenWindow()) {
      return;
    }
    _panel = state._showing(expanded: true);
  }

  /// Docks the panel beside the chat again. A review a chat's Code door
  /// gave the window in the project's Code ([CodeHeld.from]) goes back into
  /// that door, docked beside the chat, as it stands, the project's Code's
  /// panel closing (A156; review.md, *Round 4*, rule 2: "collapse brings it
  /// back beside the chat").
  ///
  /// Threads' lane where that has the window.
  void collapse() {
    if (state.laneShown?.expanded ?? false) return collapseLane();
    final held = state.code;
    if (state.givenBy case final chat?) {
      final review = held.review;
      _panel = state.closed;
      ref.read(openChatIdProvider.notifier).open(chat);
      if (review == null) return;
      final Object? owner = chat;
      final door = ref.read(sidePanelsProvider)[owner] ?? const SidePanel();
      _panel = door._showing(
        kind: PanelKind.code,
        expanded: false,
        code: CodeHeld(
          of: door.code.of,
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

  /// What a ‹, and Escape once no step is left inside what the panel shows,
  /// does: [go], [collapseOr] the panel first; but a review opened from a
  /// lane goes back to it at once, given the window too (github.md, *Pull
  /// requests, Collaborators*).
  void _out(VoidCallback go) =>
      state.shows == PanelKind.code &&
          state.namedShown == null &&
          _inLane(_owner)
      ? go()
      : collapseOr(go);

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
  /// It with its page, a review, moved to Code with what showed beside it: a
  /// review is never a page (A156).
  SidePanel _reviewToCode() => SidePanel(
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
    webFrom: webPage == null ? null : webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: CodeHeld(
      of: code.of,
      shows: code.shows,
      review: agentPage,
      reviewShows: pageShows,
      reviewGoes: pageGoes,
      reviewThreads: pageThreads,
    ),
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
  );

  /// It without what shows, one of its [things], which leaves nothing in its
  /// place under its kind but what stood there beside it, a page of Ruddr's
  /// beside a site.
  SidePanel _left() => switch (shows) {
    PanelKind.decisions => _showing(
      decision: null,
      page: PanelPage.decision,
      thread: false,
    ),
    PanelKind.pages when webPage != null && agentPage != null => _showing(
      webPage: null,
    ),
    PanelKind.pages => _showing(
      agentPage: null,
      webPage: null,
      webFrom: null,
      pageShows: const PageList(),
      pageThreads: false,
    ),
    PanelKind.code when code.reviewing != null => _showing(
      code: code._with(reviewing: null),
    ),
    PanelKind.code when namedShown != null => _showing(
      code: code._with(named: code.named.sublist(0, code.named.length - 1)),
    ),
    PanelKind.code => _showing(code: code._withoutReview()),
    PanelKind.routines => _holdingRoutines(
      null,
      kind: kind,
      expanded: expanded,
    ),
    PanelKind.background when background!.opened.length > 1 => _showing(
      background: background!.back,
    ),
    PanelKind.background => _showing(background: null),
    PanelKind.issue => _showing(issue: issue?.uncovered),
    PanelKind.threads || PanelKind.terminals || PanelKind.find => this,
  };

  /// It showing [page] under Pages, at what [shows] names, in place of the
  /// page or the list Pages held: on screen, at the head's left, the sites
  /// beside it as they were (live.md, *Round 2*).
  SidePanel _opening(PageId page, {required PageShows shows}) => SidePanel(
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
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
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
    spot: spot,
    webPage: url,
    webFrom: from,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
  );

  /// It without the page of Ruddr's it held, the site at [url] from
  /// [from] on screen.
  SidePanel _withoutHeldPage(Uri url, {required ChatId? from}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    kind: PanelKind.pages,
    pageGoes: pageGoes,
    webPage: url,
    webFrom: from,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
  );

  /// It showing chat [chat]'s threads as [shows] says, the one you were in
  /// left open as you open another ([threadsOpen]), the rest as it was.
  ///
  /// With room for its lane, where [fits], it stands there, and the panel stays
  /// as it is, but one given the window, which docks as Threads takes the
  /// window in its place.
  SidePanel _threading(ChatId chat, ThreadShows shows, {required bool fits}) =>
      fits
      ? _threadsAs(
          chat,
          shows: shows,
          open: _leftOpen(chat, shows),
          lane: open && whole
              ? const ThreadsLane(expanded: true)
              : laneOpen
              ? lane
              : const ThreadsLane(),
          expanded: false,
        )
      : SidePanel(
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
          lane: lane,
          over: _overOf(PanelKind.threads),
          code: code,
          terminalsOf: terminalsOf,
          background: background,
          routines: routines,
          issue: issue,
        );

  /// It with [chat]'s threads as given in place of its own, none for null,
  /// and with nothing else of it changed but how wide it is, where [expanded]
  /// says.
  SidePanel _threadsAs(
    ChatId? chat, {
    ThreadShows shows = const ThreadList(),
    Set<ChatThreadId> open = const {},
    ThreadsLane? lane,
    PanelKind? over,
    PanelKind? kind,
    bool? expanded,
  }) => SidePanel(
    decision: decision,
    expanded: expanded ?? this.expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    kind: kind ?? this.kind,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    spot: spot,
    webPage: webPage,
    webFrom: webFrom,
    decisionsOf: decisionsOf,
    threadsOf: chat,
    threadShows: shows,
    threadsOpen: open,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
    find: find,
  );

  /// It without its chat's threads, the rest as it was.
  SidePanel _withoutThreads() => _threadsAs(null);

  /// It with the window [side]'s again, which Expand had given it, where that
  /// still stands: the panel's or Threads', in its lane or in the panel.
  SidePanel _givingWindow(ActedIn? side) => switch (side) {
    ActedIn.lane when laneOpen => _threadsAs(
      threadsOf,
      shows: threadShows,
      open: threadsOpen,
      lane: const ThreadsLane(expanded: true),
    ),
    ActedIn.lane => _threadsAs(
      threadsOf,
      shows: threadShows,
      open: threadsOpen,
      lane: lane,
      over: over,
      expanded: shows == PanelKind.threads,
    ),
    ActedIn.panel => _finding(find, expanded: true),
    ActedIn.chat || null => this,
  };

  /// It with its lane docked, where that has the window, which the panel has
  /// in its place when [given] it.
  SidePanel _laneDocked({bool given = false}) => !_laneCovers
      ? this
      : _threadsAs(
          threadsOf,
          shows: threadShows,
          open: threadsOpen,
          lane: const ThreadsLane(),
          expanded: given ? true : null,
        );

  /// It with [other]'s threads, in their lane as there, the rest as it was.
  SidePanel _threadsFrom(SidePanel other) => _threadsAs(
    other.threadsOf,
    shows: other.threadShows,
    open: other.threadsOpen,
    lane: other.lane,
  );

  /// The cards that stand open in the lane, which stay so as the panel beside
  /// it goes on to something else; those in the panel fold as you leave
  /// Threads.
  Set<ChatThreadId> get _openInLane => laneOpen ? threadsOpen : const {};

  /// The kind [kind] takes the place of as it comes to show: what shows, for
  /// Threads ([over]); else as it was.
  PanelKind? _overOf(PanelKind? kind) {
    final under = underFind;
    return kind != PanelKind.threads || under.shows == PanelKind.threads
        ? over
        : under.open
        ? under.shows
        : null;
  }

  /// What it shows once its Threads goes, standing over the rest of it: the
  /// kind it stood over ([over]), docked, or nothing.
  SidePanel _underThreads() {
    final rest = _withoutThreads();
    final kind = over;
    if (kind != null && rest.underFind.held.contains(kind)) {
      return rest._threadsAs(null, kind: kind, expanded: false);
    }
    return const SidePanel()._finding(find, expanded: false);
  }

  /// It as a window stands it, with room for Threads' lane where [fits]
  /// (threads.md, *A lane on a wide window*). Threads that shows in the panel
  /// takes its lane, what it stood over showing again beside it, and one that
  /// waited for room goes back to it; without room, Threads stands in the
  /// panel over what that held, unless you were in that, given the window.
  SidePanel _laidIn({required bool fits}) {
    if (fits) {
      if (threadsOf == null || laneOpen) return this;
      final shown = underFind.shows == PanelKind.threads;
      if (!shown && lane == null) return this;
      return (shown ? _underThreads() : _withoutThreads())._threadsAs(
        threadsOf,
        shows: threadShows,
        open: threadsOpen,
        lane: ThreadsLane(expanded: find == null && shown && expanded),
      );
    }
    if (!laneOpen) return this;
    final under = underFind;
    final covered = under._coversLane;
    return _threadsAs(
      threadsOf,
      shows: threadShows,
      open: threadsOpen,
      lane: const ThreadsLane(waits: true),
      over: under.open ? under.shows : null,
      kind: covered ? null : PanelKind.threads,
      expanded: find == null ? covered || lane!.expanded : expanded,
    );
  }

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
  /// a version forgets the version, a decision given what you had seen of the
  /// one it held, and its page forgets where it was handed over to open.
  SidePanel _showing({
    Object? decision = _kept,
    Object? agentPage = _kept,
    Object? webPage = _kept,
    Object? webFrom = _kept,
    bool? expanded,
    bool? thread,
    PanelPage? page,
    int? version,
    PanelKind? kind,
    PageShows? pageShows,
    bool? pageThreads,
    Set<ChatThreadId>? threadsOpen,
    CodeHeld? code,
    Object? background = _kept,
    Object? issue = _kept,
  }) {
    T kept<T>(Object? given, T held) =>
        identical(given, _kept) ? held : given as T;
    final shown = page ?? this.page;
    return SidePanel(
      decision: kept(decision, this.decision),
      expanded: expanded ?? this.expanded,
      thread: thread ?? this.thread,
      seenAtOpen: identical(decision, _kept) ? seenAtOpen : null,
      page: shown,
      version: shown == PanelPage.version ? version ?? this.version : null,
      agentPage: kept(agentPage, this.agentPage),
      kind: kind ?? this.kind,
      pageShows: pageShows ?? this.pageShows,
      pageGoes: pageGoes,
      pageThreads: pageThreads ?? this.pageThreads,
      pagesOf: pagesOf,
      webPage: kept(webPage, this.webPage),
      webFrom: kept(webFrom, this.webFrom),
      decisionsOf: decisionsOf,
      threadsOf: threadsOf,
      threadShows: threadShows,
      threadsOpen:
          threadsOpen ??
          (laneOpen || kind == null || kind == this.kind
              ? this.threadsOpen
              : const {}),
      lane: lane,
      over: _overOf(kind),
      code: code ?? this.code,
      terminalsOf: terminalsOf,
      background: kept(background, this.background),
      routines: routines,
      issue: kept(issue, this.issue),
      find: kind == null ? find : null,
    );
  }

  /// It with [find] over what it holds, or with none.
  SidePanel _finding(FindHeld? find, {required bool expanded}) => SidePanel(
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
    threadsOpen: threadsOpen,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
    find: find,
  );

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
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: chat,
    background: background,
    routines: routines,
    issue: issue,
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
      _holdingRoutines(null, kind: kind, expanded: expanded, find: find);

  SidePanel _holdingRoutines(
    ({ChatId of, String? name})? routines, {
    required PanelKind kind,
    required bool expanded,
    FindHeld? find,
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
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
    find: find,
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
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    background: background,
    routines: routines,
    issue: issue,
    find: find,
  );

  /// It listing [chat]'s pages under Pages, in place of the page it held,
  /// given the window when [expanded], [kind]'s showing.
  SidePanel _listing(
    ChatId chat, {
    required bool expanded,
    PanelKind kind = PanelKind.pages,
  }) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    kind: kind,
    pageGoes: pageGoes,
    pagesOf: chat,
    decisionsOf: decisionsOf,
    threadsOf: threadsOf,
    threadShows: threadShows,
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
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
    threadsOpen: _openInLane,
    lane: lane,
    over: over,
    code: code,
    terminalsOf: terminalsOf,
    background: background,
    routines: routines,
    issue: issue,
  );

  /// It without its page, which has gone and was opened [from]: the site on
  /// screen beside it, else the chat's pages it was picked from, in its
  /// place, else another kind it holds, else nothing.
  SidePanel _withoutPage(Place from) {
    // The site on screen beside it stays.
    if (webPage case final url?) return _withoutHeldPage(url, from: webFrom);
    if (from case (PlaceKind.pages, final ChatId chat)) {
      return _listing(chat, expanded: expanded, kind: kind);
    }
    return _showing(
      agentPage: null,
      webFrom: null,
      pageShows: const PageList(),
      pageThreads: false,
    )._orClosed();
  }

  /// It without its review, which has gone and was opened [from]: the chat's
  /// code it was picked from, in its place, or nothing under Code.
  SidePanel _withoutReview(Place from) => _showing(
    code: switch (from) {
      (PlaceKind.code, final ChatId chat) => code._listing(chat),
      _ => const CodeHeld(),
    }._with(named: code.named),
  )._orClosed();

  /// It without its decision, which has gone and was opened [from]: the
  /// chat's decisions it was picked from, in its place, else another kind it
  /// holds, else nothing.
  SidePanel _withoutDecision(Place from) => switch (from) {
    (PlaceKind.decisions, final ChatId chat) => _listingDecisions(
      chat,
      kind: kind,
    ),
    _ => _showing(
      decision: null,
      page: PanelPage.decision,
      thread: false,
    )._orClosed(),
  };

  /// It with the page it holds, an issue's, held as that issue, [held], which
  /// shows where the page did (A752), the rest as it was.
  SidePanel _pageToIssue(IssueHeld held) => _showing(
    agentPage: null,
    pageShows: const PageList(),
    pageThreads: false,
    issue: held,
    kind: pageShown == null ? null : PanelKind.issue,
  );

  /// It without its issue, the rest as it was.
  SidePanel _withoutIssue() => _showing(issue: null)._orClosed();

  /// It at the kind that shows of what it still holds, or closed with
  /// nothing.
  SidePanel _orClosed() => open ? _showing(kind: shows) : closed;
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

/// The options an answer to a decision at [view] gives, in the decision's
/// order, however they were picked: what your answer on its way, [going],
/// gave, else what you [picked].
List<String> answeredWith(
  DecisionView view, {
  required List<String> picked,
  DecisionGiving? going,
}) => switch (going) {
  DecisionGiving(note: false, :final options) => options,
  _ => [
    for (final option in view.options)
      if (picked.contains(option.id)) option.id,
  ],
};

/// What decision [id]'s message box is known by, which keeps the images
/// waiting in it to go with what its field gives (S192).
KeptBox decisionDraft(DecisionId id) => PlaceBox(DraftPlace.decision(id));

/// What the box your [note] on decision [id] is edited in, as it waits, is
/// known by.
KeptBox decisionEditDraft(DecisionId id, String note) =>
    PlaceBox(DraftPlace.decision(id, 'edit:$note'));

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

/// [decision] as your answer of [options] makes it, in the frame you give
/// it, as the server will once it takes it (S76): open, it
/// waits on its agent with your answer, which its options' titles name;
/// one that waits [withNotes] for Send notes waits on no one, with it
/// (S136). Its card folds, its counts fall and its panel passes on at once
/// ([decisionsProvider]). The server's row brings it once it holds your
/// answer, or once the decision is no longer open, as its agent settled it
/// meanwhile, whose word stands.
Touch<Decision> answering(
  DecisionId decision,
  List<TitledOption> options, {
  required bool withNotes,
  ActsOn<Decision> on = decisionActs,
}) => Touch(
  on,
  decision,
  makes: (held) => !held.open
      ? held
      : held.copyWith(
          waitsOn: () => withNotes ? null : WaitsOn.agent,
          waitsSince: () => null,
          answered: () => options,
        ),
  shows: (held) =>
      !held.open ||
      (held.answered != null &&
          listEquals(
            [for (final option in held.answered!) option.id],
            [for (final option in options) option.id],
          )),
);

/// [options] of [view], by id, each with the title its answer names it by.
List<TitledOption> _titled(DecisionView view, List<String> options) =>
    List.unmodifiable([
      for (final option in options)
        TitledOption(
          option,
          view.options.where((each) => each.id == option).firstOrNull?.title ??
              '',
        ),
    ]);

class DecisionFieldNotifier extends Notifier<DecisionField> {
  /// An answer read for its page's notes ([withPageNotes]) before it goes:
  /// another meanwhile, from the card or the panel, sends nothing.
  bool _answering = false;

  /// Your latest answer's way to the server, whatever it comes to: a note
  /// you give while it's on its way goes after it (A426).
  Future<void> _answered = Future<void>.value();

  /// Your answer of [options] to [decision], as it touches the
  /// decisions' list and, where its chat's model holds it, the chat's card
  /// ([answering]): it stands in each until each tells it.
  List<Touch<Decision>> _answeringIn(
    Decision decision,
    List<TitledOption> options, {
    required bool withNotes,
  }) => [
    answering(id, options, withNotes: withNotes),
    if (ref
            .read(chatModelsProvider)[decision.chat]
            ?.decisions
            .containsKey(id) ??
        false)
      answering(id, options, withNotes: withNotes, on: chatDecisionActs),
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
      ..listen(boxBesideProvider.select((all) => all[box]), (_, beside) {
        state = _beside(state, beside);
        _followAnswers(picked: state.repicked);
      });
    final field = _beside(
      DecisionField(words: ref.read(composerDraftsProvider)[box] ?? ''),
      ref.read(boxBesideProvider)[box],
    );
    _answers = null;
    _followAnswers(picked: field.repicked);
    return field;
  }

  /// Hears the decision's thread while a pick stands in the field, and the
  /// number of the last answer it held as you picked, once it's read.
  ProviderSubscription<AsyncValue<DecisionView>>? _answers;
  int? _pickedPast;

  /// While options are [picked], an answer of yours from another device clears
  /// them, as this one's clears its own (L693): you picked them before it. Its
  /// thread says so, however long this device was away; what you'd begun
  /// writing stands, as its box's. Picks that come back with an answer refused
  /// stand [past] the last answer they first did.
  void _followAnswers({required bool picked, int? past}) {
    if (!picked) {
      _answers?.close();
      _answers = null;
      _pickedPast = null;
      return;
    }
    if (_answers != null) return;
    _pickedPast = past;
    final hears = _answers = ref.listen(
      decisionViewProvider(id),
      (_, view) => _heardAnswers(view.value),
    );
    _heardAnswers(hears.read().value);
  }

  void _heardAnswers(DecisionView? view) {
    if (view == null) return;
    final answers = [
      for (final entry in view.thread)
        if (entry.kind == DecisionEntryKind.answer) entry,
    ];
    if (_pickedPast case final past?) {
      if (answers.any(
        (answer) =>
            entryNumberOf(answer.id) > past &&
            switch (answer.sendId) {
              final sendId? => !sentFromHere(sendId),
              null => false,
            },
      )) {
        _keepBeside(picks: null, pin: state.pin);
      }
    } else {
      _pickedPast = answers.fold<int>(
        0,
        (last, answer) => math.max(last, entryNumberOf(answer.id)),
      );
    }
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
  void _keepBeside({
    required List<String>? picks,
    required String pin,
    int? past,
  }) {
    ref.read(boxBesideProvider.notifier)
      ..put(decisionDraft(id), _picks, picks)
      ..put(decisionDraft(id), _pin, pin == 'q' ? null : pin);
    state = state.copyWith(
      picked: picks ?? const [],
      repicked: picks != null,
      pin: pin,
    );
    _followAnswers(picked: state.repicked, past: past);
  }

  /// The field holds nothing, what it held given, as an [answer] or a note,
  /// but for its picks where it [leaves] them.
  void _clear({required bool leaves, required bool answer}) {
    ref
        .read(composerDraftsProvider.notifier)
        .sent(decisionDraft(id), answer: answer);
    final picks = leaves && state.repicked ? state.picked : null;
    _keepBeside(picks: picks, pin: 'q');
    state = DecisionField(picked: picks ?? const [], repicked: picks != null);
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
  /// the field holds, or its words alone as a [note], whatever it picked,
  /// which stays picked, with the images waiting in its box, each marker its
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
    bool note = false,
    void Function(String answer)? passes,
  }) async {
    final giving = note
        ? noteOf(state)
        : givingOf(state, decision, view, done: done);
    // The server takes one answer at a time: another while one is on its
    // way sends nothing, as the server would refuse it once it took the
    // first.
    if (giving == null ||
        (!giving.note &&
            (_answering || ref.read(answersGoingProvider).containsKey(id)))) {
      return null;
    }
    final given = state;
    final past = _pickedPast;
    // The picks and the pin that go with it, which its field lets go of now.
    final beside = ref
        .read(boxBesideProvider.notifier)
        .extraOf(decisionDraft(id));
    final boxImages = ref.read(composerImagesProvider.notifier);
    final (:text, :images) = boxImages.take(decisionDraft(id), giving.words);
    _clear(leaves: note, answer: !giving.note);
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
              ToDecisionNote(
                id,
                chat: decision.chat,
                version: view.version,
                pin: giving.pin,
              ),
              from: decisionDraft(id),
              beside: beside,
              after: after,
              picks: picks,
              landed: (sendId, {made}) =>
                  decisionEntrySent(id, sendId, made: made),
              words: kept.text,
              images: images,
              chips: kept.chips,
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
      final options = _titled(view, giving.options);
      final going = ref
          .read(actsProvider.notifier)
          .actThatWaits(
            _answeringIn(decision, options, withNotes: withNotes),
            (waits) => _sends(
              ToAnswer(
                id,
                chat: decision.chat,
                version: view.version,
                options: options,
                withNotes: withNotes,
              ),
              from: decisionDraft(id),
              beside: beside,
              words: kept.text,
              chips: kept.chips,
              picks: picks,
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
      if (ref.mounted) _refused(decision, back(), refused.reason, past: past);
    } catch (error, stack) {
      // What failed before it went, as the window's list of pages that
      // tells whether it waits with them: nothing went. One that went and
      // lost its answer stays on its way, saying so past its wait (A425's
      // answer 2).
      if (ref.mounted && !went) {
        _refused(decision, back(), neverReached, past: past);
      }
      reportError(error, stack, 'while giving a decision your words');
    } finally {
      if (marked) _answering = false;
    }
    return null;
  }

  /// Sends your answer [to] this decision, with your [words] and [images],
  /// and the [picks] of their [chips] its agent takes: on its way in the
  /// decision's thread, as a note is ([goingProvider]), until the entry it
  /// made takes its place or the server refuses it (A568). Written in the
  /// field, it's [from] there, with what it kept [beside] them. [waits] is
  /// told as it waits for the server.
  Future<DecisionEntry> _sends(
    ToAnswer to, {
    required void Function() waits,
    Object? from,
    String? beside,
    String words = '',
    List<MessageChip> chips = const [],
    FutureOr<List<MessageChip>>? picks,
    List<YourImage> images = const [],
  }) => ref
      .read(goingProvider.notifier)
      .send(
        decisionDraft(id),
        to,
        landed: (sendId, {made}) => decisionEntrySent(id, sendId, made: made),
        from: from,
        beside: beside,
        words: words,
        chips: chips,
        picks: picks,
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
    final word = check.checkAnswer.word;
    var went = false;
    _answering = true;
    try {
      final withNotes = await withPageNotes(check);
      final going = ref
          .read(actsProvider.notifier)
          .actThatWaits(
            _answeringIn(check, const [], withNotes: withNotes),
            (waits) => _sends(
              ToAnswer(
                id,
                chat: check.chat,
                version: view.version,
                options: const [],
                withNotes: withNotes,
              ),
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
        _refused(check, null, neverReached);
      }
      reportError(error, stack, 'while answering a check');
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
  void _refused(
    Decision decision,
    DecisionField? given,
    String reason, {
    int? past,
  }) {
    if (given != null) _giveBack(given, past: past);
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
  /// others since, or another device answered [past] the last answer it knew.
  void _giveBack(DecisionField given, {int? past}) {
    final since = state;
    final kept = since.picked.isEmpty ? given : since;
    _keepBeside(
      picks: kept.repicked ? kept.picked : null,
      pin: since.pin == 'q' ? given.pin : since.pin,
      past: past,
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
  final words = field.words;
  final note = noteOf(field);
  final picked = answeredWith(view, picked: field.picked);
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

/// What [field]'s words give as a note, whatever it picked; null with none.
/// They're as written: they're trimmed as they go, once their pictures are
/// tokens, as every note is ([DecisionFieldNotifier.give]; A343).
DecisionGiving? noteOf(DecisionField field) => field.words.trim().isEmpty
    ? null
    : DecisionGiving.note(field.pin, field.words);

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
/// be blocking current work"; L280): by since when each waits on you
/// ([Decision.onYouSince]), the later first, one whose time isn't known
/// after those whose is, and of two at once the one the server opened later,
/// by id.
List<Decision> _newestFirst(List<Decision> decisions) =>
    decisions..sort((a, b) {
      final waits = laterFirst(a.onYouSince, b.onYouSince);
      return waits != 0 ? waits : b.id.value.compareTo(a.id.value);
    });

/// Whether [a] opened before [b] (below 0), after it (above 0), or is it:
/// by when each opened, one whose time isn't known after those whose is,
/// and of two at once by id, the order the server opens them in.
int _byOpening(Decision a, Decision b) {
  final opened = soonerFirst(a.openedAt, b.openedAt);
  return opened != 0 ? opened : a.id.value.compareTo(b.id.value);
}

/// Passes on from [answered], which [holder]'s panel has open, as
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
  ).of(holder, (PlaceKind.decision, answered.id));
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
    case (PlaceKind.view, (final ProjectId project, ProjectPage _))
        when answered.project == project:
      return [
        for (final decision in all)
          if (decision.project == project) decision,
      ];
    case (PlaceKind.chat || PlaceKind.decisions, final ChatId chat):
      final decisions = read(chatDecisionsProvider(chat));
      if (decisions.any((decision) => decision.id == answered.id)) {
        return fromItOn(decisions);
      }
    case _:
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
