import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:ruddr_client/standing.dart' show PageStanding;
import 'package:ruddr_client/waits_for_post.dart' show joinedWords;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/box_draft.dart' show DraftPlace;
import '../model/chat.dart' show ChatId;
import '../model/chat_model.dart' show ChatPageState;
import '../model/count_label.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/page_changes.dart';
import '../model/page_elements.dart' show renderedMarkdownOf;
import '../model/project.dart' show ProjectId;
import '../model/review.dart' show notesInGitHub, reviewDraftsOf;
import '../model/shortcuts.dart' show MessageChip;
import 'chat_models.dart' show modelPagesProvider;
import 'decisions_state.dart';
import 'kept_boxes.dart';
import 'kept_follow.dart';
import 'left_kept.dart';
import 'list_groups.dart';
import 'on_its_way.dart' show ViewWait, readingOf, waitOf;
import 'page_texts.dart';
import 'page_web.dart';
import 'review_state.dart' show reviewShownProvider;
import 'review_threads.dart'
    show ReviewThread, ThreadsPlaced, reviewThreadsProvider;
import 'send_to.dart';

// What of a page waits, which the server counts a project's pages by too
// (S621).
export 'package:ruddr_client/standing.dart' show PageStanding;

// What the window keeps of the pages agents draw (decisions.md, *A page in
// the app*): each one's row and view, its questions, what it read of each
// as it showed it, and what changed between its versions as rendered.

/// A page as the live chat model that holds it has it: that model's chat,
/// and the page as it stands there.
typedef HeldPage = ({ChatId chat, ChatPageState state});

/// Page [id]'s card as whoever holds it has it (A138), the one resolution
/// every reader of a page's row and card takes, the pane's head, a chat's
/// list, its Others and Projects' count alike: the page's own chat's live
/// model, whose copy names that chat as the page's; else a live model whose
/// turn holds it; none while no live model holds it, when the server's list
/// answers for it. Two models that each name their own chat, as a page
/// moves between them, give every reader the same one. The pane's body
/// never reads it: its version and thread come from the page's own read
/// ([pageViewProvider]; S527).
///
/// It's as your acts on their way make it ([chatPageActs]; A519).
final heldPageProvider = Provider.autoDispose.family<HeldPage?, PageId>((
  ref,
  id,
) {
  final held = ref.watch(heldPagesProvider.select((held) => held[id]));
  if (held == null) return null;
  final state = actedOn(ref, chatPageActs, id, held.state);
  return identical(state, held.state) ? held : (chat: held.chat, state: state);
});

/// Each page the live models hold, by its id: as its own chat's holds it,
/// else as the first other whose turn does; your acts on their way aren't in
/// it ([heldPageProvider]).
final heldPagesProvider = Provider<Map<PageId, HeldPage>>((ref) {
  bool own(HeldPage held) => held.state.page.chat == held.chat;
  final pages = <PageId, HeldPage>{};
  for (final (chat, held) in ref.watch(modelPagesProvider)) {
    for (final MapEntry(key: id, value: state) in held.entries) {
      final here = (chat: chat, state: state);
      final had = pages[id];
      if (had == null || own(here) && !own(had)) pages[id] = here;
    }
  }
  return pages;
});

/// Page [id]'s row, from whoever holds the page ([heldPageProvider]),
/// whenever a live model does, which the server keeps current (S166); the
/// server's list's only for a page no live model holds, null while it lists
/// none. So a page opened from a chat's Pages or its card opens as what it
/// is, a review as a review, with its title and its chat, whatever the list
/// has come to. Wherever it comes from, it's as your acts on their way make
/// it (A519).
final agentPageProvider = Provider.autoDispose.family<AgentPage?, PageId>((
  ref,
  id,
) {
  final held = ref.watch(
    heldPageProvider(id).select((held) => held?.state.page),
  );
  final told =
      held ??
      ref.watch(
        agentPagesProvider.select(
          (pages) => pages.value?.where((page) => page.id == id).firstOrNull,
        ),
      ) ??
      ref.watch(
        issuePagesProvider.select(
          (pages) => pages.value?.where((page) => page.id == id).firstOrNull,
        ),
      );
  if (told != null) return told;
  final opened = ref.watch(
    openedIssuePagesProvider.select((pages) => pages[id]),
  );
  return opened == null ? null : actedOn(ref, issuePageActs, id, opened);
});

/// Page [id]'s row as the models or the server's lists tell it, the pages' or
/// the issues', as [reads] has them. What runs as one of them tells its news
/// reads the row with this, never by [agentPageProvider], which the same news
/// may not have reached yet: it would be made of what they held before, then a
/// second time in the frame ([askedOn] is the same of a question).
AgentPage? pageRowTold(
  T Function<T>(ProviderListenable<T> provider) reads,
  PageId id,
) =>
    reads(heldPagesProvider)[id]?.state.page ??
    reads(
      agentPagesProvider,
    ).value?.where((page) => page.id == id).firstOrNull ??
    reads(issuePagesProvider).value?.where((page) => page.id == id).firstOrNull;

/// Whether the app knows what page [id] is (A751): once its row says so, a
/// file's or a review, or the lists read since you opened it came without it,
/// as one that's gone, which its pane says. On its way until then, and where a
/// list can't be read, why: its place draws nothing of a file meanwhile
/// ([pageWaitOf]), and an issue's nothing ever, since it goes on to its issue.
final pageNamedProvider = Provider.autoDispose.family<AsyncValue<void>, PageId>(
  (ref, id) {
    final issue = ref.watch(
      agentPageProvider(
        id,
      ).select((page) => page == null ? null : page.issue != null),
    );
    if (issue != null) {
      return issue ? const AsyncLoading() : const AsyncData(null);
    }
    final listed = ref.watch(issuePagesProvider.select(readingOf));
    return listed.hasValue
        ? ref.watch(_readForProvider(id).select(readingOf))
        : listed;
  },
);

/// The pages read again as page [id], which the lists have no row of, first
/// shows: they may be from before it, as on a phone that slept since.
final _readForProvider = FutureProvider.autoDispose.family<void, PageId>(
  (ref, id) => ref.watch(backendProvider).readPagesAgain(),
  // Its place says why, with Try again.
  retry: (_, _) => null,
);

/// What page [page]'s place waits for before it can show a page
/// ([pageNamedProvider]): null once it knows what it is.
ViewWait? pageWaitOf(WidgetRef ref, PageId page) => waitOf(
  ref.watch(pageNamedProvider(page)),
  reading: 'Reading the page',
  failed: "Couldn't read the page",
  again: () => ref.invalidate(
    ref.read(issuePagesProvider).hasValue
        ? _readForProvider(page)
        : issuePagesProvider,
  ),
);

/// The issues opened in this window, by their pages, as each opened (S591;
/// github.md, *An issue, opened*): its view puts it here
/// ([OpenedIssuePages.put]), held by the chat the issue names as that
/// moves, for every reader of a page's row to find it
/// ([agentPageProvider]) till the server tells it among the issues' pages
/// ([issuePagesProvider]).
final openedIssuePagesProvider =
    NotifierProvider<OpenedIssuePages, Map<PageId, AgentPage>>(
      OpenedIssuePages.new,
    );

class OpenedIssuePages extends Notifier<Map<PageId, AgentPage>> {
  @override
  Map<PageId, AgentPage> build() => const {};

  /// Issue page [page] opened, or the chat that holds it moved.
  void put(AgentPage page) {
    if (state[page.id] != page) state = {...state, page.id: page};
  }
}

/// What each page's own read last told, its latest version with its
/// thread, by its id, kept in memory for the window's life: a page you
/// opened before opens on it at once, and its read's snapshot brings what
/// changed (loading.md, *What it read rises in as the face goes*). Nothing
/// goes to the device's disk.
final pageViewsKeptProvider = Provider<Map<PageId, AgentPageView>>((_) => {});

/// Page [id]'s latest version as its pane shows it, with its thread, as
/// its own read has it ([PageViewFollow]), failed too: on its way till it
/// first comes, its pane standing as still bars where its lines will be
/// (S527; chat-open/p2 A), and as it last told from its first frame once
/// it came before. What a chat's model holds of it is its card's alone,
/// never its pane's.
final pageViewProvider = NotifierProvider.autoDispose
    .family<PageViewFollow, AsyncValue<AgentPageView>, PageId>(
      PageViewFollow.new,
    );

/// Whether page [id]'s own read has told its view since it opened
/// ([KeptFollow.told]): false while what its pane shows is what the read
/// kept from before, or nothing yet. What the page does once, as it opens,
/// on what the server holds now waits for it, as a review's open on what
/// waits on you (A230).
final pageViewToldProvider = Provider.autoDispose.family<bool, PageId>((
  ref,
  id,
) {
  ref.watch(pageViewProvider(id));
  return ref.read(pageViewProvider(id).notifier).told;
});

/// Follows page [key]'s own read of its latest version, with its thread,
/// from what it last told ([pageViewsKeptProvider]), as a project's
/// artifacts are followed ([KeptFollow]): read again when its row tells of
/// a new version, which comes only on a new watch, the last one standing
/// till it comes. A page the server refuses fails it, while it has told
/// none.
class PageViewFollow extends KeptFollow<PageId, AgentPageView> {
  PageViewFollow(super.key);

  @override
  Map<PageId, AgentPageView> get kept => ref.read(pageViewsKeptProvider);

  /// What the server tells of it, as your acts on it on their way make it
  /// ([pageViewActs]; A425): a note you resolve stands resolved from the
  /// frame you ask.
  @override
  Stream<AgentPageView> follow() {
    ref.watch(agentPageProvider(key).select((page) => page?.latestVersion));
    return listedWithActs(
      ref,
      pageViewActs,
      ref.watch(backendProvider).watchAgentPage(key).map((view) => [view]),
      (view) => view.page,
    ).map((views) => views.single);
  }
}

/// Whether your act on [page]'s thread [thread], its note's number or
/// GitHub's thread's id, has been on its way past [Acts.wait], its answer
/// not come: its card says On its way in its time's place (A425's answer
/// 2). Each act on a page's thread names the thread ([Act.what]).
final pageThreadLateProvider = Provider.family<bool, (PageId, Object)>(
  (ref, of) => ref.watch(
    actsProvider.select(
      (acts) => acts.any(
        (act) =>
            act.late &&
            act.what == of.$2 &&
            act.touchesKey(pageViewActs, of.$1),
      ),
    ),
  ),
);

/// [page]'s view as your words written in its note [note] make it, as the
/// server will once it takes them (threads.md: "Writing opens it again";
/// A425): open again where it stood resolved, from the frame you send
/// them. The server's view brings it once the note stands open there, or
/// is gone.
Touch<AgentPageView> writingIn(PageId page, String note) {
  bool open(AgentPageView view) =>
      view.notes.where((each) => each.id == note).firstOrNull?.open ?? true;
  return Touch(
    pageViewActs,
    page,
    makes: (held) => open(held) ? held : held.openedAgain(note),
    shows: open,
  );
}

/// What your new note sent with [sendId] is known by on its page until the
/// server numbers it ([notingOn]).
String goingNoteId(String sendId) => 'going:$sendId';

/// Whether [entry] is your new note on its way ([notingOn]), whose words
/// its thread draws as what goes from its box ([goingFrom]).
bool noteOnItsWay(PageEntry entry) => entry.id?.startsWith('going:') ?? false;

/// The page of your new note [kept], going to [to], with that note on it,
/// as the server will put it there, on its way again after a restart
/// (A517): the page, or its margin, lists it until the server's view holds
/// the one sent with its id.
Touch<AgentPageView> notingOn(KeptSend kept, ToNewNote to) => Touch(
  pageViewActs,
  to.page,
  makes: (held) {
    if (_holdsSent(held, kept.sendId)) return held;
    final note = goingNote(kept, to);
    final id = note.id;
    return held.gainedAll([
      note,
      if (to.via == NewNoteVia.comment)
        PageEntry(
          kind: PageEntryKind.draft,
          at: kept.at,
          id: '$id:draft',
          note: id,
          words: kept.words,
          byYou: true,
        ),
    ]);
  },
  shows: (held) => _holdsSent(held, kept.sendId),
);

/// Your new note [kept], going to [to], as its page holds it on its way. A
/// comment is the draft of a note begun with no words of yours.
PageEntry goingNote(KeptSend kept, ToNewNote to) {
  final id = goingNoteId(kept.sendId);
  final comments = to.via == NewNoteVia.comment;
  return PageEntry(
    kind: PageEntryKind.note,
    at: kept.at,
    id: id,
    note: id,
    words: comments ? '' : kept.words,
    chips: comments ? const [] : kept.chips,
    version: to.version,
    path: to.path,
    text: to.text,
    address: to.address,
    quoted: to.quoted,
    asksDraft: to.via == NewNoteVia.draft,
  );
}

/// The box your [note] on [page], or your reply, is edited in, as it waits.
KeptBox pageEditDraft(PageId page, String note) =>
    PlaceBox(DraftPlace.page(page, 'edit:$note'));

/// [page]'s view as [kept], your edit of [note], a note or a reply of yours
/// on it that waits, makes it, as the server will (S136; A517): its words
/// in the place of those it had.
Touch<AgentPageView> editingOnPage(PageId page, String note, KeptSend kept) =>
    Touch(
      pageViewActs,
      page,
      makes: (held) => _holdsSent(held, kept.sendId)
          ? held
          : held.gained(
              PageEntry(
                kind: PageEntryKind.edit,
                at: kept.at,
                edits: note,
                words: kept.words,
                chips: kept.chips,
              ),
            ),
      shows: (held) => _holdsSent(held, kept.sendId),
    );

/// [page]'s view as your comment for GitHub, or your edit of a draft of
/// one, [words], sent [at] with [sendId], makes it, as the server will
/// (S258, S516; A517): the draft in [note]'s thread, in place of
/// the one you edit there or, where your comment [joins] it, under it; or yours
/// in GitHub's [thread], begun with no words where there's none yet, under one
/// that stands (A620).
Touch<AgentPageView> draftingIn(
  PageId page, {
  String? note,
  bool joins = false,
  ({int id, String path})? thread,
  required String words,
  required DateTime at,
  required String sendId,
}) => Touch(
  pageViewActs,
  page,
  makes: (held) {
    if (_holdsSent(held, sendId)) return held;
    final id = goingNoteId(sendId);
    final standing =
        note ??
        (thread == null ? null : notesInGitHub(held.notes)[thread.id]?.id);
    if (standing == null && thread == null) return held;
    final waiting = note == null || joins
        ? reviewDraftsOf(held.thread)[standing]
        : null;
    return held.gainedAll([
      if (standing == null)
        PageEntry(
          kind: PageEntryKind.note,
          at: at,
          id: id,
          note: id,
          words: '',
          path: thread!.path,
          github: thread.id,
        ),
      PageEntry(
        kind: PageEntryKind.draft,
        at: at,
        id: '$id:draft',
        note: standing ?? id,
        words: switch (waiting?.words) {
          final waiting? => joinedWords(waiting, words),
          null => words,
        },
        byYou: true,
      ),
    ]);
  },
  shows: (held) => _holdsSent(held, sendId),
);

/// Whether [view] holds what your words sent with [sendId] made.
bool _holdsSent(AgentPageView view, String sendId) =>
    view.thread.any((entry) => entry.madeBy(sendId));

/// [page]'s view as your resolve of its note [note] [at] makes it, as the
/// server will (S81, S304): your resolve in its thread, read as far as its
/// last words of yours or its agent's, so that its card folds into
/// Resolved in the frame you ask. The server's view brings it once the
/// note no longer stands open, by your resolve or another meanwhile.
Touch<AgentPageView> resolvingNote(
  PageId page,
  String note, {
  required DateTime at,
}) {
  bool resolved(AgentPageView view) =>
      !(view.notes.where((each) => each.id == note).firstOrNull?.open ?? false);
  return Touch(
    pageViewActs,
    page,
    makes: (held) {
      final found = held.notes.where((each) => each.id == note).firstOrNull;
      if (found == null || !found.open) return held;
      return held.gained(
        PageEntry(
          kind: PageEntryKind.resolve,
          at: at,
          note: note,
          upTo: found.thread.fold<int>(
            0,
            (last, each) => each.yours || each.kind == PageEntryKind.agentNote
                ? math.max(last, entryNumberOf(each.id))
                : last,
          ),
          byYou: true,
        ),
      );
    },
    shows: resolved,
  );
}

/// The entry your words sent with [sendId] made, as page [id]'s view
/// holds it, as its pane shows it ([pageViewProvider]), which takes their
/// place where they stood on their way (A338): the one carrying [sendId]
/// (S491), or the note or write an edit sent with it went into (A347), or,
/// once the server answered it [made], the one with its id, as a server
/// before S491 carries no send's id; null until it holds it. An edit
/// answered with no send's id, by a server before S497, is [made] itself:
/// such a server streams it with none either, and an edit isn't kept as
/// itself (S136), so nothing in the thread would ever be it.
ProviderListenable<PageEntry?> pageEntrySent(
  PageId id,
  String sendId, {
  PageEntry? made,
}) => pageViewProvider(id).select(
  (view) => switch (made) {
    PageEntry(kind: PageEntryKind.edit, sendId: null) => made,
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

/// What a send whose end only the server's answer says reads before that
/// answer, in [pageEntrySent]'s place: nothing, as a review's single
/// comment, which GitHub may still refuse (S516), or an issue's note from a
/// glance, whose page isn't known before (A429).
final ProviderListenable<PageEntry?> pageEntryAnswered = Provider<PageEntry?>(
  (_) => null,
);

/// The same once the server answered with [made]: that, where no page the
/// window holds would ever bring it.
ProviderListenable<PageEntry?> pageEntryAnsweredBy(PageEntry? made) =>
    made == null ? pageEntryAnswered : Provider((_) => made);

/// Reads page [id]'s own view again, as Try again does once its read
/// failed ([pageViewProvider]).
void readPageViewAgain(WidgetRef ref, PageId id) =>
    ref.invalidate(pageViewProvider(id));

/// The page [decision] is a question of: its project's page of its topic;
/// null for a decision on no page, or one whose page the window hasn't.
AgentPage? pageOfQuestion(List<AgentPage> pages, Decision decision) =>
    decision.onPage
    ? pages
          .where(
            (page) =>
                page.project == decision.project &&
                page.topic == decision.topic,
          )
          .firstOrNull
    : null;

/// What every line calls [page] by its topic, as [reads] has its project: its
/// topic's words, as `Decisions page`, or, for a PR's review, its repository
/// and number (L752; [AgentPage.nameLabel]); for an issue's, as [_issueCalled]
/// says it (A755).
String pageCalled(
  T Function<T>(ProviderListenable<T> provider) reads,
  AgentPage page,
) => switch (_issueNamedBy(page)) {
  final issue? => _issueCalled(reads, issue),
  null => page.nameLabel,
};

/// What names an issue in a line: its project, its number and the repository
/// it's of, in lower case, null where nothing says.
typedef _IssueNamed = ({ProjectId project, int number, String? repository});

_IssueNamed? _issueNamedBy(AgentPage page) => switch (page.issue) {
  final number? => (
    project: page.project,
    number: number,
    repository: page.repository,
  ),
  null => null,
};

/// [issue]'s number, as `#6150`, with its repository before it, as
/// `harbor-dev/harbor#6150`, where its project reads another now, or none.
String _issueCalled(
  T Function<T>(ProviderListenable<T> provider) reads,
  _IssueNamed issue,
) {
  final (:project, :number, :repository) = issue;
  final its = reads(
    projectsProvider.select(
      (all) =>
          switch (all.value?.where((each) => each.id == project).firstOrNull) {
            final read? => read.gitHub?.toLowerCase() == repository,
            // Not read yet: nothing says it reads another.
            null => true,
          },
    ),
  );
  return its || repository == null ? '#$number' : '$repository#$number';
}

/// Page [PageId]'s [pageCalled]; null while the window holds no row of it.
final pageCalledProvider = Provider.autoDispose.family<String?, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  return page == null ? null : pageCalled(ref.watch, page);
});

/// What every line calls [decision]'s topic, as [reads] has the issues: its
/// words, or, for an issue's, whose page lists no questions ([pageOfTopic]),
/// as that page is called ([pageCalled]; A755). Nothing else of that page, as
/// a reply on it, draws the line anew.
String topicCalled(
  T Function<T>(ProviderListenable<T> provider) reads,
  Decision decision,
) {
  final issue = reads(
    issuePagesProvider.select(
      (pages) => switch (pageOfTopic(pages.value ?? const [], decision)) {
        final page? => _issueNamedBy(page),
        null => null,
      },
    ),
  );
  return issue == null
      ? topicLabelOf(decision.topic)
      : _issueCalled(reads, issue);
}

/// [decision]'s name where its topic isn't said beside it, as a line in its
/// chat: `Shell P8`, since a chat with two topics can have two P8s; its topic
/// as [topicCalled] says it.
String decisionCalled(
  T Function<T>(ProviderListenable<T> provider) reads,
  Decision decision,
) => '${topicCalled(reads, decision)} ${decision.codeLabel}';

/// Decision [DecisionId]'s [decisionCalled]; null while the window lists none.
final decisionCalledProvider = Provider.autoDispose.family<String?, DecisionId>(
  (ref, id) {
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    return decision == null ? null : decisionCalled(ref.watch, decision);
  },
);

/// The page [decision] counts with on its chat's row (shell.md, *What
/// waits rides on its chat's row*; needs-you/p2 E, n17): of [pages], its
/// project's page of its topic, whether or not it is pinned on it, as a
/// page is its topic's; null with none.
AgentPage? pageOfTopic(List<AgentPage> pages, Decision decision) => pages
    .where(
      (page) =>
          page.project == decision.project && page.topic == decision.topic,
    )
    .firstOrNull;

/// Whether an answer to [decision] waits with its page's notes for Send
/// notes (S136; decisions.md, *An answer waits with them*): it is a
/// question of a page of [pages] whose notes go together. At once, or on
/// no page, it goes as it's given.
bool answersWithNotes(List<AgentPage> pages, Decision decision) =>
    pageOfQuestion(pages, decision)?.notes == PageNotes.together;

/// Page [id]'s open questions (decisions.md, *Questions as decisions on the
/// page*): its project's decisions of its topic pinned to it, waiting or
/// not blocking, in the order they were opened.
final pageQuestionsProvider = Provider.autoDispose
    .family<List<Decision>, PageId>((ref, id) {
      final page = ref.watch(agentPageProvider(id));
      if (page == null) return const [];
      final decisions =
          ref.watch(decisionsProvider).value ?? const <Decision>[];
      return [
        for (final decision in decisions)
          if (decision.open &&
              decision.onPage &&
              decision.project == page.project &&
              decision.topic == page.topic)
            decision,
      ];
    });

/// Page [id]'s settled questions (L135): its project's decisions of its
/// topic pinned to it, settled, built or withdrawn, in the order they were
/// opened. They stay among its threads, under Resolved.
final pageSettledQuestionsProvider = Provider.autoDispose
    .family<List<Decision>, PageId>((ref, id) {
      final page = ref.watch(agentPageProvider(id));
      if (page == null) return const [];
      final decisions =
          ref.watch(decisionsProvider).value ?? const <Decision>[];
      return [
        for (final decision in decisions)
          if (!decision.open &&
              decision.onPage &&
              decision.project == page.project &&
              decision.topic == page.topic)
            decision,
      ];
    });

/// Whether your [entry] on decision [question]'s thread waits to be sent with
/// the notes of [page], the page it is a question of: a note (S81), or your
/// answer (S136), while the page's notes go together, that its agent
/// wasn't given.
bool waitsWithNotes(Decision question, AgentPage? page, DecisionEntry entry) =>
    (entry.kind == DecisionEntryKind.note ||
        entry.kind == DecisionEntryKind.answer) &&
    page?.notes == PageNotes.together &&
    question.unsent(entryNumberOf(entry.id));

/// Whether your [entry] on [decision]'s thread went to its agent, which
/// wasn't given it yet (L96): a note that doesn't wait with the notes of
/// [page], the page it is a question of, if any ([waitsWithNotes]).
bool decisionNoteQueued(
  Decision decision,
  AgentPage? page,
  DecisionEntry entry,
) =>
    entry.kind == DecisionEntryKind.note &&
    !waitsWithNotes(decision, page, entry) &&
    !decision.given(entryNumberOf(entry.id));

/// Whether the newest of your notes and answers on [decision], in its
/// [view]'s thread, went to its agent, which wasn't given it yet (L96): a
/// note as [decisionNoteQueued] has it, with the notes of [page], the page
/// it is a question of, if any; an answer that doesn't wait with them
/// ([waitsWithNotes]).
bool newestQueued(Decision decision, AgentPage? page, DecisionView view) =>
    switch (view.thread
        .where(
          (entry) =>
              entry.kind == DecisionEntryKind.note ||
              entry.kind == DecisionEntryKind.answer,
        )
        .lastOrNull) {
      null => false,
      final note when note.kind == DecisionEntryKind.note => decisionNoteQueued(
        decision,
        page,
        note,
      ),
      final answer =>
        !waitsWithNotes(decision, page, answer) &&
            !decision.given(entryNumberOf(answer.id)),
    };

/// Page [id]'s questions, open or settled: its project's decisions of its
/// topic pinned to it, in the order they were opened.
final pageEveryQuestionProvider = Provider.autoDispose
    .family<List<Decision>, PageId>((ref, id) {
      final page = ref.watch(agentPageProvider(id));
      if (page == null) return const [];
      final decisions =
          ref.watch(decisionsProvider).value ?? const <Decision>[];
      return [
        for (final decision in decisions)
          if (decision.onPage &&
              decision.project == page.project &&
              decision.topic == page.topic)
            decision,
      ];
    });

/// One of yours that waits to be sent with a page's notes ([toSendOn]).
@immutable
sealed class ToSend {
  const ToSend();

  /// Its words as they'd go, its pictures' tokens in them, and those pictures.
  String get words;
  List<String> get images;
  List<MessageChip> get chips;

  /// What it's known by among the others.
  String get key;
}

/// Your note, or your write in a thread, [entry].
final class NoteToSend extends ToSend {
  const NoteToSend(this.entry);

  final PageEntry entry;

  /// Its thread, by its note's number.
  String get thread => entry.note ?? entry.id ?? '';

  @override
  String get words => entry.words ?? '';

  @override
  List<String> get images => entry.images;

  @override
  List<MessageChip> get chips => entry.chips;

  @override
  String get key => 'note:${entry.id}';
}

/// Your note on [question], or your answer to it, [entry].
final class QuestionToSend extends ToSend {
  const QuestionToSend(this.question, this.entry);

  final Decision question;
  final DecisionEntry entry;

  @override
  String get words => entry.text ?? '';

  @override
  List<String> get images => entry.images;

  @override
  List<MessageChip> get chips => entry.chips;

  @override
  String get key => 'question:${question.id.value}:${entry.id}';
}

/// What of yours waits to be sent on page [id] (S81; decisions.md, *A page's
/// notes go together or at once*): its notes and writes, and your notes on its
/// questions, a settled one's too, which waits with them as the server holds
/// it, and your answers to its questions that wait with them (S136), each one
/// line its agent gets with Send notes. None while its notes go at once, but
/// on a review no agent holds, whose Ask an agent gives them all ([toSendOn]).
/// The one reading of them: what the button counts
/// ([pageNotesToSendProvider]), lists as you rest on it (A710), and sends
/// ([PageActions.sendNotes], [PageActions.keepEdits]).
final pageToSendProvider = Provider.autoDispose.family<List<ToSend>, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  final together = page?.notes == PageNotes.together;
  if (page == null || !together && !page.unheldReview) return const [];
  return toSendOn(page, ref.watch(pageViewProvider(id)).value, [
    if (together)
      for (final question in ref.watch(pageEveryQuestionProvider(id)))
        (
          question,
          ref.watch(decisionViewProvider(question.id)).value?.thread ??
              const <DecisionEntry>[],
        ),
  ]);
});

/// How many of yours wait to be sent on page [id] ([pageToSendProvider]).
final pageNotesToSendProvider = Provider.autoDispose.family<int, PageId>(
  (ref, id) => ref.watch(pageToSendProvider(id).select((all) => all.length)),
);

/// [all], what waits to be sent on a page ([toSendOn]), in the page's order: by
/// where each one's element stands in it, [reading], a thread's in the order
/// you wrote them; or a review's by its [threads], in its code's order
/// ([threadsInCode]). Those whose place isn't known, or is gone, come after, in
/// the order they're listed.
List<ToSend> toSendInOrder(
  List<ToSend> all, {
  required PageReading reading,
  List<ReviewThread>? threads,
}) {
  final inReview = {
    for (final (at, thread) in (threads ?? const <ReviewThread>[]).indexed)
      ?thread.note?.id: at,
  };
  int? placeOf(ToSend each) => switch (each) {
    NoteToSend(:final thread) =>
      threads == null ? reading.notes[thread] : inReview[thread],
    QuestionToSend(:final question) => reading.questions[question.id],
  };
  final placed =
      [
        for (final (at, each) in all.indexed)
          (each: each, place: placeOf(each), at: at),
      ]..sort(
        (a, b) => switch ((a.place, b.place)) {
          (final x?, final y?) when x != y => x.compareTo(y),
          (_?, null) => -1,
          (null, _?) => 1,
          _ => a.at.compareTo(b.at),
        },
      );
  return [for (final (:each, place: _, at: _) in placed) each];
}

/// The page of project [ProjectId]'s issue [int], of the repository it reads
/// now, once it was opened in Ruddr (S591); null for none. An issue of that
/// number of a repository it read before has a page of its own, which is never
/// this one's (A754).
final issuePageProvider = Provider.autoDispose
    .family<AgentPage?, (ProjectId, int)>((ref, key) {
      final (project, number) = key;
      final reads = ref.watch(projectGitHubProvider(project))?.toLowerCase();
      bool its(AgentPage page) =>
          page.project == project &&
          page.issue == number &&
          (page.repository ?? reads) == reads;
      return ref.watch(
            issuePagesProvider.select(
              (pages) => pages.value?.where(its).firstOrNull,
            ),
          ) ??
          ref.watch(
            openedIssuePagesProvider.select(
              (pages) => pages.values.where(its).firstOrNull,
            ),
          );
    });

/// How many of your notes on page [PageId] no agent was given yet, which go
/// with an ask that gives it to one, waiting or not: an issue's go at once,
/// and none of them went while no chat works on it (S591).
final pageNotesToGiveProvider = Provider.autoDispose.family<int, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  if (page == null) return 0;
  return ref.watch(pageViewProvider(id)).value?.notGivenOn(page).length ?? 0;
});

/// What of yours waits to be sent on [page], as [view], its latest version, and
/// [questions], each of its questions with its thread, hold it
/// ([pageToSendProvider]); none while its notes go at once. On a review no
/// agent holds, what Ask an agent gives with it: every note no agent was
/// given, its notes going together or at once (S567).
List<ToSend> toSendOn(
  AgentPage page,
  AgentPageView? view,
  Iterable<(Decision, List<DecisionEntry>)> questions,
) => switch (page) {
  AgentPage(unheldReview: true) => [
    for (final entry in view?.waitingOn(page) ?? const <PageEntry>[])
      NoteToSend(entry),
  ],
  AgentPage(notes: PageNotes.together) => [
    for (final entry in view?.waitingOn(page) ?? const <PageEntry>[])
      NoteToSend(entry),
    for (final (question, thread) in questions)
      for (final entry in thread)
        if (waitsWithNotes(question, page, entry))
          QuestionToSend(question, entry),
  ],
  _ => const [],
};

/// How many of yours wait to be sent on [page] ([toSendOn]). A page's card
/// counts them from its chat's model (A131).
int notesToSendOn(
  AgentPage page,
  AgentPageView? view,
  Iterable<(Decision, List<DecisionEntry>)> questions,
) => toSendOn(page, view, questions).length;

/// What [count], how many notes wait to be sent, says on a page's card and
/// its row: `2 notes to send`.
String notesToSendLabel(int count) => '${countLabel(count, 'note')} to send';

/// What of a page waits, as [view], its latest version with its thread,
/// and [questions], those asked on it, have it, with [toSend] of your
/// notes waiting to be sent ([notesToSendOn]): its open questions by whom
/// each waits on, and its open threads where [noteStandingOf] stands
/// them, by their last word, as its list of threads does. A
/// review's, [review], its threads as its list's Threads holds them
/// ([ThreadsPlaced]), GitHub's by their last word of their comments
/// and your note together, so that its bar's Threads, the phone's and
/// its list's tab count alike. A page's list reads them from its chat's
/// model (A138), its open pane from what it reads.
PageStanding pageStandingOf(
  AgentPageView? view,
  Iterable<Decision> questions, {
  required int toSend,
  ThreadsPlaced? review,
}) => PageStanding.of(
  threads: switch (review) {
    final review? => [
      for (final MapEntry(:key, :value) in review.standing.entries)
        for (final _ in value) key,
    ],
    null => (view?.notes ?? const <PageNote>[]).map(noteStandingOf),
  },
  questions: questions.map((question) => question.turn),
  toSend: toSend,
);

/// Where [note] stands in its list's three groups (navigation.md, *Every
/// list in three groups*; A151's answer 7), as its thread reads
/// ([ThreadStanding]).
Standing noteStandingOf(PageNote note) => note.standing;

/// What of page [id] waits, by kind, and so where it stands
/// ([pageStandingOf]), as its open pane reads it: its version and its
/// thread as it read them, its questions as the decisions list them.
final pageStandingProvider = Provider.autoDispose.family<PageStanding, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  if (page == null) return const PageStanding();
  return pageStandingOf(
    ref.watch(pageViewProvider(id)).value,
    ref.watch(pageQuestionsProvider(id)),
    toSend: ref.watch(pageNotesToSendProvider(id)),
    // Its threads placed once, as its list's Threads holds them, once the
    // review is read.
    review: page.review && ref.watch(reviewShownProvider(id)).hasValue
        ? ref.watch(reviewThreadsProvider(id))
        : null,
  );
});

/// What the window read of a page as it showed it (decisions.md, *Notes on
/// elements and states*): the names of its states by their addresses, and
/// where each note and question stands in the page, in its order, and what
/// each question's element is called; a note whose element the version
/// removed stands nowhere, as gone; and where the page stands now.
@immutable
class PageReading {
  const PageReading({
    this.names = const {},
    this.notes = const {},
    this.questions = const {},
    this.questionsOn = const {},
    this.at = '',
  });

  /// Each state's name by its address, as `{'#d-card': 'From the card'}`.
  final Map<String, String> names;

  /// Each note's place in the page by its number, as the page last showed:
  /// null for one whose element is gone.
  final Map<String, int?> notes;

  /// Each question's place in the page: null for one whose element the
  /// page hasn't.
  final Map<DecisionId, int?> questions;

  /// What each question's element is called, as its selector found it in
  /// the page as loaded, for one the page has.
  final Map<DecisionId, String> questionsOn;

  /// The address of the state the page stands at, as it last told, as
  /// `#a-optb`; empty at its own start.
  final String at;

  /// The name of the state at [address], as the page last read it, or the
  /// address itself while it hasn't.
  String nameOf(String address) =>
      names[address] ?? (address.isEmpty ? 'its start' : address);

  /// Whether note [note]'s element is gone, as the page last showed.
  bool gone(String note) => notes.containsKey(note) && notes[note] == null;

  PageReading copyWith({
    Map<String, String>? names,
    Map<String, int?>? notes,
    Map<DecisionId, int?>? questions,
    Map<DecisionId, String>? questionsOn,
    String? at,
  }) => PageReading(
    names: names ?? this.names,
    notes: notes ?? this.notes,
    questions: questions ?? this.questions,
    questionsOn: questionsOn ?? this.questionsOn,
    at: at ?? this.at,
  );

  @override
  bool operator ==(Object other) =>
      other is PageReading &&
      mapEquals(other.names, names) &&
      mapEquals(other.notes, notes) &&
      mapEquals(other.questions, questions) &&
      mapEquals(other.questionsOn, questionsOn) &&
      other.at == at;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(names.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(notes.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(questions.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(questionsOn.entries.map((e) => (e.key, e.value))),
    at,
  );
}

/// What the window read of page [id], kept while the window runs.
final pageReadingProvider =
    NotifierProvider.family<PageReadingNotifier, PageReading, PageId>(
      PageReadingNotifier.new,
    );

class PageReadingNotifier extends Notifier<PageReading> {
  PageReadingNotifier(this.page);

  final PageId page;

  @override
  PageReading build() => const PageReading();

  /// Keeps [names], each state's name by its address; an address the page
  /// has no tab for keeps the name it had.
  void named(Map<String, String?> names) {
    final kept = {...state.names};
    for (final MapEntry(key: address, value: name) in names.entries) {
      if (name != null && name.isNotEmpty) kept[address] = name;
    }
    if (!mapEquals(kept, state.names)) state = state.copyWith(names: kept);
  }

  /// Keeps [address] as the state the page stands at now.
  void standsAt(String address) {
    if (address != state.at) state = state.copyWith(at: address);
  }

  /// Keeps where each note and question stands, as the page showed them,
  /// and what each question's element is called.
  void placed({
    required Map<String, int?> notes,
    required Map<DecisionId, int?> questions,
    Map<DecisionId, String> questionsOn = const {},
  }) {
    final next = state.copyWith(
      notes: notes,
      questions: questions,
      questionsOn: questionsOn,
    );
    if (next != state) state = next;
  }
}

/// Where each page in the side panel stands, as its pane tells while it
/// shows, for Reopen to hand over (A54), for the panel the chat area leaves
/// to keep (A60), and for the window to keep for the next start as it moves
/// (A490).
final pageSpotsProvider = Provider<PageSpots>((ref) {
  final spots = PageSpots();
  ref.onDispose(spots.dispose);
  return spots;
});

/// It tells who listens as a page it knows moves ([moved]).
class PageSpots extends ChangeNotifier {
  final _panes =
      <
        PageId,
        ({Future<PageSpot?> Function() spot, PageSpot? Function() here})
      >{};

  /// Has [spot] tell where page [page] stands, while its pane shows it, as
  /// the page says it, and [here] as the pane last heard it.
  void tell(
    PageId page,
    Future<PageSpot?> Function() spot, {
    required PageSpot? Function() here,
  }) => _panes[page] = (spot: spot, here: here);

  /// Stops [spot] telling where page [page] stands, as its pane goes.
  void forget(PageId page, Future<PageSpot?> Function() spot) {
    if (_panes[page]?.spot == spot) _panes.remove(page);
  }

  /// Where page [page] stands now; null while no pane shows it, or it
  /// can't tell yet.
  Future<PageSpot?> of(PageId page) async => await _panes[page]?.spot();

  /// Says that a page moved, as its pane hears it: to another state,
  /// further down, or its list over it or not.
  void moved() => notifyListeners();

  /// Where page [page] stands as its pane last heard it, at once: its
  /// state, as far down as the page last told as it scrolled, and its list
  /// over it or not; null while no pane shows it.
  PageSpot? here(PageId page) => _panes[page]?.here();
}

/// [notes] as the page's list shows them (the decisions page's *A note on
/// the page*, How it behaves 4; *Its thread*, 4): the open ones in page
/// order, then the resolved ones, then those whose element is gone, each
/// kind by its place, and one the page hasn't placed yet after those it
/// has, in the order written.
List<PageNote> notesInPageOrder(List<PageNote> notes, PageReading reading) {
  int rank(PageNote note) => reading.gone(note.id)
      ? 2
      : note.open
      ? 0
      : 1;
  final indexed = notes.indexed.toList()
    ..sort((a, b) {
      final byRank = rank(a.$2).compareTo(rank(b.$2));
      if (byRank != 0) return byRank;
      final placeA = reading.notes[a.$2.id], placeB = reading.notes[b.$2.id];
      return switch ((placeA, placeB)) {
        (final x?, final y?) when x != y => x.compareTo(y),
        (_?, null) => -1,
        (null, _?) => 1,
        _ => a.$1.compareTo(b.$1),
      };
    });
  return [for (final (_, note) in indexed) note];
}

/// [questions] in page order, by their elements' places in the page; one
/// the page hasn't placed after those it has, by its code's number.
List<Decision> questionsInPageOrder(
  List<Decision> questions,
  PageReading reading,
) {
  int number(Decision decision) =>
      int.tryParse(decision.code.replaceAll(RegExp('[^0-9]'), '')) ?? 0;
  return [...questions]..sort((a, b) {
    final placeA = reading.questions[a.id], placeB = reading.questions[b.id];
    return switch ((placeA, placeB)) {
      (final x?, final y?) when x != y => x.compareTo(y),
      (_?, null) => -1,
      (null, _?) => 1,
      _ => number(a).compareTo(number(b)),
    };
  });
}

/// Version [key].$2 of page [key].$1, as rendered, its own script run
/// (pages.md, *K4's results*): read once, off the window, and kept as long as
/// a page that compared it shows, then among those you left
/// ([pageChangesProvider]). It renders [key].$3, the file the version opens
/// with ([AgentPageView.file]), as the window shows it: a Markdown page's as
/// the app draws it (A756), by its blocks, so that its changes are theirs
/// (L245).
final renderedPageProvider = FutureProvider.autoDispose
    .family<List<RenderedElement>, (PageId, int, String)>((ref, key) async {
      final (id, version, file) = key;
      if (markdownDrawnAs(file) case final markdown?) {
        final texts = AgentPageTexts(ref.watch(backendProvider), id);
        return renderedMarkdownOf(
          await texts.read((version: version, file: file)),
          mdx: isMdx(markdown),
        );
      }
      final web = ref.watch(pageWebProvider);
      final root = web.pageRoot(id);
      try {
        return await web.render(await root.urlOf(version, file));
      } finally {
        unawaited(root.drop());
      }
    }, retry: (_, _) => null);

/// Two versions of a page to compare: the page, the older, the newer, and the
/// file they open with.
typedef PageVersions = (PageId, int, int, String);

/// What the window keeps of the pages you left ([pagesLeftOf]).
final pagesLeftKeptProvider = Provider(
  (ref) => pagesLeftOf(ref, rendered: 8 * 1024 * 1024, changes: 1024 * 1024),
);

/// What's kept of the pages you left (A729): their versions as rendered, within
/// [rendered] bytes, 8 MiB being those of some dozen pages; and, apart, what
/// changed between them, a few paths a page, within [changes] bytes. What
/// changed since you looked stays past those until you see it, so that a page
/// you open again shows it in its first frame.
({LeftKept<PageVersions> rendered, LeftKept<PageVersions> changes}) pagesLeftOf(
  Ref ref, {
  required int rendered,
  required int changes,
}) => (
  rendered: LeftKept(within: rendered, keepsLast: false),
  changes: LeftKept(
    within: changes,
    keepsLast: false,
    waits: (versions) {
      if (!ref.mounted) return false;
      final (id, from, to, _) = versions;
      final page = ref.read(agentPageProvider(id));
      return page != null &&
          !page.dropped &&
          page.seenVersion == from &&
          page.latestVersion == to;
    },
  ),
);

/// What changed in page [key].$1 from version [key].$2 to [key].$3, both as
/// rendered from [key].$4, the file its versions open with
/// ([renderedPageProvider]): none when they differ too much to compare.
///
/// It stays while a page watches it, shown or kept built out of sight, and
/// among the pages you left once none does ([pagesLeftOf]). The two versions
/// stay beside it while a page shows it, and then among those you left: the
/// next one published is compared with one of them, and so waits for its own
/// rendering alone. One that failed goes as you leave it, and is read again as
/// its page shows again.
final pageChangesProvider = FutureProvider.autoDispose
    .family<PageChanges, PageVersions>((ref, key) async {
      final (id, from, to, file) = key;
      if (from == to) return PageChanges.none;
      ref.watch(pageWebProvider);
      final kept = ref.read(pagesLeftKeptProvider);
      final stays = ref.keepAlive();
      // The window holds them, never this provider, which a page out of sight
      // still watches: what's let go of them goes then too. Both asked for at
      // once, so that one that a page showed a moment ago is still here.
      final versions = [
        for (final version in [from, to])
          ref.container.listen(
            renderedPageProvider((id, version, file)).future,
            (_, _) {},
          ),
      ];
      void letGo() {
        for (final version in versions) {
          version.close();
        }
      }

      var rendered = 0;
      var outlined = 0;
      var shows = true;
      var watches = 0;
      void renderedLeft() {
        if (shows || versions.first.closed) return;
        kept.rendered.left(key, bytes: rendered, go: letGo);
      }

      void changesLeft() {
        if (watches > 0) return;
        kept.changes.left(key, bytes: outlined, go: stays.close);
      }

      ref
        ..onCancel(() {
          shows = false;
          renderedLeft();
        })
        ..onResume(() {
          shows = true;
          kept.rendered.opened(key);
        })
        ..onAddListener(() {
          watches++;
          kept.changes.opened(key);
        })
        ..onRemoveListener(() {
          watches--;
          changesLeft();
        })
        // None may be let go while one goes.
        ..onDispose(() {
          kept.rendered.opened(key);
          kept.changes.opened(key);
          scheduleMicrotask(letGo);
        });
      try {
        final [older, newer] = await Future.wait([
          for (final version in versions) version.read(),
        ]);
        final changes = changesOf(older, newer) ?? PageChanges.none;
        rendered = bytesOfRendered(older) + bytesOfRendered(newer);
        outlined = bytesOfChanges(changes);
        // Left before it was compared.
        renderedLeft();
        changesLeft();
        return changes;
      } catch (_) {
        stays.close();
        rethrow;
      }
    }, retry: (_, _) => null);
