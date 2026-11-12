import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'pages_state.dart';
import 'rail_state.dart';

// What the window keeps of the decisions (decisions.md): each one's view,
// read as its panel or its row needs it, the side panel that shows one, and
// what its capture bar shows.

/// Decision [id] as its panel shows it, read again when its row tells of a
/// new version, which comes only on a new watch (decisions.get): until it
/// comes, the last one stays. A decision the server refuses fails it, and
/// it stays failed.
final decisionViewProvider = StreamProvider.autoDispose
    .family<DecisionView, DecisionId>((ref, id) {
      ref.watch(
        decisionsProvider.select(
          (decisions) => decisions.value
              ?.where((decision) => decision.id == id)
              .firstOrNull
              ?.latestVersion,
        ),
      );
      return ref.watch(backendProvider).watchDecision(id);
    }, retry: (_, _) => null);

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

/// The question of decision [id] as its row says it, once its view is read:
/// its topic and code for one the server refuses to show.
final _questionProvider = Provider.autoDispose.family<String?, DecisionId>((
  ref,
  id,
) {
  final view = ref.watch(decisionViewProvider(id));
  if (view.value case final view?) return view.question;
  if (!view.hasError) return null;
  final decision = ref
      .watch(decisionsProvider)
      .value
      ?.where((decision) => decision.id == id)
      .firstOrNull;
  return decision == null
      ? null
      : '${decision.topicLabel} ${decision.codeLabel}';
});

/// Each open decision, in the order they were opened, from the moment its
/// question is read, so that its row comes whole (decisions-app.md, A36's
/// answer 1).
final listedDecisionsProvider = Provider<List<ListedDecision>>((ref) {
  final decisions = ref.watch(decisionsProvider).value ?? const <Decision>[];
  return [
    for (final decision in decisions)
      if (decision.open)
        if (ref.watch(_questionProvider(decision.id)) case final question?)
          ListedDecision(decision, question),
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

/// The side panel's tabs (app.css's `.panel-h .tabs`): Artifacts, for a
/// page its agent draws, and Decisions. App waits for the app under
/// development (SPEC §28).
enum PanelTab { artifacts, decisions }

/// What a page's column shows beside it (the decisions page's *A page in the
/// app*): its open questions and notes, a note's thread, or a question.
@immutable
sealed class PageShows {
  const PageShows();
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

/// What the side panel shows (shell.md, *One side panel*): a decision, in
/// its Decisions tab, a page its agent draws, a web page by its address or
/// a chat's list of pages, in its Artifacts tab, or nothing while it is
/// closed; which of them shows,
/// while it holds both;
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
    this.tab = PanelTab.decisions,
    this.pageShows = const PageList(),
    this.pageGoes = 0,
    this.pageThreads = false,
    this.pagesOf,
    this.spot,
    this.webPage,
    this.webFrom,
  });

  /// The decision it holds, or null while it holds none.
  final DecisionId? decision;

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

  /// The page it holds, or null while it holds none.
  final PageId? agentPage;

  /// The tab you chose, of those it has something for.
  final PanelTab tab;

  /// What [agentPage]'s column shows.
  final PageShows pageShows;

  /// How many times you picked where the page goes: each pick, of a row, a
  /// dot or a marker, takes the page to its element again.
  final int pageGoes;

  /// Whether, docked, [agentPage]'s threads stand in the margin beside it
  /// (decisions.md, *A note is its thread, beside its element*; L57): from
  /// Threads, a thread or a question picked to show, or a new note, until
  /// Threads again or Escape. The panel widens by the margin meanwhile, or
  /// takes the window when the chat can't keep its least beside it. Given
  /// the window, the margin stands there anyway.
  final bool pageThreads;

  /// The chat whose pages the Artifacts tab lists (design page 9, *The
  /// chat's pages*): in [agentPage]'s place while it holds none, and the
  /// list [agentPage] was picked from, which its bar goes back to, while it
  /// holds one. Null for a page opened from anywhere else, which goes back
  /// to a chat's list all the same ([pagesBackOf]).
  final ChatId? pagesOf;

  /// Where [agentPage] opens, as the window Reopen replaced left it (A54),
  /// or as the chat area left it to show another's panel (A60), rather than
  /// at what [pageShows] names; null for a page opened since. What the panel
  /// shows next forgets it.
  final PageSpot? spot;

  /// The web page the Artifacts tab holds in a page's place, by its address
  /// as its own links last took it (decisions.md, *Any page by its
  /// address*), or null while it holds none.
  final Uri? webPage;

  /// The chat [webPage] was opened from, which the panel's head names, as
  /// it names a page's; null for none.
  final ChatId? webFrom;

  /// Whether the Artifacts tab has something: a page, a web page, or a
  /// chat's list.
  bool get hasArtifacts =>
      agentPage != null || webPage != null || pagesOf != null;

  /// Whether it is open: it holds a decision, a page, a web page or a
  /// chat's list.
  bool get open => decision != null || hasArtifacts;

  /// The tab that shows: the one chosen, while it has something, else the
  /// other.
  PanelTab get shows => switch (tab) {
    PanelTab.artifacts when hasArtifacts => PanelTab.artifacts,
    PanelTab.decisions when decision != null => PanelTab.decisions,
    _ => hasArtifacts ? PanelTab.artifacts : PanelTab.decisions,
  };

  /// The page that shows, while its tab does.
  PageId? get pageShown => shows == PanelTab.artifacts ? agentPage : null;

  /// The web page that shows, while its tab does.
  Uri? get webShown => shows == PanelTab.artifacts ? webPage : null;

  /// The chat whose list of pages shows, while its tab does and it holds no
  /// page or web page.
  ChatId? get pagesShown =>
      shows == PanelTab.artifacts && agentPage == null && webPage == null
      ? pagesOf
      : null;

  /// The decision that shows, while its tab does.
  DecisionId? get decisionShown =>
      shows == PanelTab.decisions ? decision : null;

  /// It as it is, its page to open where [spot] says, as the chat area or a
  /// window left it (A54, A60), or at what it shows of it when [spot] is
  /// null.
  SidePanel at(PageSpot? spot) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    agentPage: agentPage,
    tab: tab,
    pageShows: pageShows,
    pageGoes: pageGoes,
    pageThreads: pageThreads,
    pagesOf: pagesOf,
    spot: spot,
    webPage: webPage,
    webFrom: webFrom,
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
      other.tab == tab &&
      other.pageShows == pageShows &&
      other.pageGoes == pageGoes &&
      other.pageThreads == pageThreads &&
      other.pagesOf == pagesOf &&
      other.spot == spot &&
      other.webPage == webPage &&
      other.webFrom == webFrom;

  @override
  int get hashCode => Object.hash(
    decision,
    expanded,
    thread,
    seenAtOpen,
    page,
    version,
    agentPage,
    tab,
    pageShows,
    pageGoes,
    pageThreads,
    pagesOf,
    spot,
    webPage,
    webFrom,
  );
}

/// The chat whose pages a page or a web page in [panel], [owner]'s, goes
/// back to, by its bar's back arrow, a web page's Back once its site can't
/// go back, or Artifacts (shell.md, *One side panel*; L60, L62): the list
/// it was picked from, or else, in a chat's panel, that chat's, however it
/// opened, from its line or card in the chat, from Needs you or by Reopen;
/// in another's, as a project view's, [pageChat]'s, the chat its page
/// belongs to. Null for a web page there. The phone's back goes where it
/// went before: to the list a page was picked from, or else to the chat.
ChatId? pagesBackOf(SidePanel panel, Object? owner, {ChatId? pageChat}) =>
    panel.pagesOf ?? (owner is ChatId ? owner : pageChat);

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
/// `main` sets from what started the app: each chat's, as Reopen handed
/// them over from the window it replaced (A54, A60), or none.
final startPanelsProvider = Provider<Map<Object?, SidePanel>>(
  (ref) => const {},
);

/// Every side panel, by what it belongs to ([panelOwnerProvider]): those
/// Reopen handed over, then each as it was left. One that holds nothing
/// isn't kept. Leaving one that holds a page keeps where the page stands,
/// for it to open there again as you come back (A54's spots).
final sidePanelsProvider =
    NotifierProvider<SidePanels, Map<Object?, SidePanel>>(SidePanels.new);

class SidePanels extends Notifier<Map<Object?, SidePanel>> {
  @override
  Map<Object?, SidePanel> build() {
    ref.listen(panelOwnerProvider, (left, _) => _leave(left));
    final start = ref.read(startPanelsProvider);
    if (start.isEmpty) return const {};
    // What the window it replaced showed that has gone since goes, as near
    // as it stands, once the window reads the server's first lists (A54).
    _onFirst(agentPagesProvider, (pages) {
      for (final MapEntry(key: owner, value: started) in start.entries) {
        final page = started.agentPage;
        final panel = state[owner];
        if (page == null || panel == null || panel.agentPage != page) continue;
        if (!pages.any((each) => each.id == page)) {
          _put(owner, panel._withoutPage(owner));
        }
      }
    });
    _onFirst(decisionsProvider, (decisions) {
      bool gone(DecisionId? id) =>
          id != null && !decisions.any((each) => each.id == id);
      for (final MapEntry(key: owner, value: started) in start.entries) {
        var panel = state[owner];
        if (panel == null) continue;
        if (started.decision == panel.decision && gone(panel.decision)) {
          panel = panel._withoutDecision();
        }
        if (panel.pageShows case PageQuestionShows(
          :final question,
        ) when started.pageShows == panel.pageShows && gone(question)) {
          panel = panel._showing(pageShows: const PageList());
        }
        _put(owner, panel);
      }
    });
    return {...start};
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

  /// Keeps [panel] as [owner]'s; one that holds nothing goes.
  void _put(Object? owner, SidePanel panel) {
    if (state[owner] == panel) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != owner) key: value,
      if (panel.open) owner: panel,
    };
  }

  /// Keeps where the page in [owner]'s panel stands as the chat area leaves
  /// it, as its pane last heard it, for the page to open there as you come
  /// back: its state, as far down, and its threads open or not.
  void _leave(Object? owner) {
    final page = state[owner]?.agentPage;
    if (page == null) return;
    final spot = ref.read(pageSpotsProvider).here(page);
    if (spot == null) return;
    // Kept after what read the owner, which may be the window building.
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      final panel = state[owner];
      if (panel == null || panel.agentPage != page) return;
      _put(owner, panel.at(spot));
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
  /// decisions on the page*).
  void open(DecisionId decision) {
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
        return openPage(page.id, shows: PageQuestionShows(decision));
      }
    }
    _panel = SidePanel(
      decision: decision,
      expanded: state.expanded,
      thread: state.thread,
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
    );
  }

  /// Opens the web page at [url] in the Artifacts tab, in place of the page
  /// or the list it held (decisions.md, *Any page by its address*), docked
  /// beside the chat unless the panel has the window already; [from], the
  /// chat it was opened from, names where it comes from.
  void openWeb(Uri url, {ChatId? from}) => _panel = SidePanel(
    decision: state.decision,
    expanded: state.expanded,
    thread: state.thread,
    seenAtOpen: state.seenAtOpen,
    page: state.page,
    version: state.version,
    tab: PanelTab.artifacts,
    pageGoes: state.pageGoes,
    webPage: url,
    webFrom: from,
  );

  /// Keeps [url] as where the web page it holds is, as its own links took
  /// it, for Reopen to hand over.
  void webAt(Uri url) {
    if (state.webPage == null || state.webPage == url) return;
    _panel = state._showing(webPage: url);
  }

  /// Opens page [page] in the Artifacts tab (decisions.md, *The file*),
  /// docked beside the chat unless the panel has the window already, what
  /// [shows] names open beside it, and the page going to its element when
  /// that is a note or a question. Opened from anywhere but a chat's list,
  /// it goes back to the list of the chat whose panel it is in, or, in a
  /// project view's, of the chat it belongs to ([pagesBackOf]).
  void openPage(PageId page, {PageShows shows = const PageList()}) =>
      _openPage(page, shows: shows, pagesOf: null);

  /// Lists [chat]'s pages in the Artifacts tab, docked beside the chat, in
  /// place of the page it held (design page 9, *The chat's pages*, How it
  /// behaves 1).
  void listPages(ChatId chat) => _panel = state._listing(chat, expanded: false);

  /// Opens page [page], picked from the list that shows, as the panel is:
  /// its bar goes back to the list (How it behaves 2).
  void pickPage(PageId page) =>
      _openPage(page, shows: const PageList(), pagesOf: state.pagesOf);

  /// Goes back from the page or the web page to the chat's pages
  /// ([pagesBackOf]): the list it was picked from, the list of the chat
  /// whose panel it is in, or, in a project view's, the list of the chat
  /// its page belongs to, docked or with the window as the panel is.
  void backToPages() {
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
    if (chat == null) return;
    _panel = state._listing(chat, expanded: state.expanded);
  }

  /// Shows what [shows] names beside the page: the page's list, or a note
  /// or a question, which takes the page to its element, docked or with the
  /// window as the panel is, docked in the margin it stands the threads in.
  void showOnPage(PageShows shows) {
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
  /// with its element, or none focused.
  void focusOnPage(PageShows shows) {
    if (state.agentPage == null) return;
    _panel = state._showing(pageShows: shows);
  }

  /// Docked, stands the page's threads in the margin beside it, the panel
  /// widening by it (L57), as Threads or a new note does.
  void openPageThreads() {
    if (state.agentPage == null || state.pageThreads) return;
    _panel = state._showing(pageThreads: true);
  }

  /// Docked, puts the page's threads away, giving the panel's width back,
  /// as Threads again or Escape does: nothing on the page stays focused.
  void closePageThreads() {
    if (!state.pageThreads) return;
    _panel = state._showing(pageThreads: false, pageShows: const PageList());
  }

  void _openPage(
    PageId page, {
    required PageShows shows,
    required ChatId? pagesOf,
  }) => _panel = SidePanel(
    decision: state.decision,
    expanded: state.expanded,
    thread: state.thread,
    seenAtOpen: state.seenAtOpen,
    page: state.page,
    version: state.version,
    agentPage: page,
    tab: PanelTab.artifacts,
    pageShows: shows,
    pageGoes: state.pageGoes + 1,
    pageThreads: shows is! PageList,
    pagesOf: pagesOf,
  );

  /// Shows [tab]'s, while it has something.
  void choose(PanelTab tab) => _panel = state._showing(tab: tab);

  /// Closes the panel, docked again for the next one it shows.
  void close() => _panel = const SidePanel();

  /// Gives the panel the whole window.
  void expand() {
    if (!state.open) return;
    _panel = state._showing(expanded: true);
  }

  /// Docks the panel beside the chat again.
  void collapse() => _panel = state._showing(expanded: false);

  /// Opens the expanded decision's thread column, or closes it.
  void toggleThread() => _panel = state._showing(thread: !state.thread);

  /// Shows the decision's history in its place (the decisions page's
  /// history state).
  void history() {
    if (state.decision == null) return;
    _panel = state._showing(page: PanelPage.history);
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
    _panel = version == latest
        ? state._showing(page: PanelPage.decision)
        : state._showing(page: PanelPage.version, version: version);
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
  /// It as it shows now, with what's given in its place: a page other than
  /// a version forgets the version, and its page forgets where it was
  /// handed over to open.
  SidePanel _showing({
    bool? expanded,
    bool? thread,
    PanelPage? page,
    int? version,
    PanelTab? tab,
    PageShows? pageShows,
    bool? pageThreads,
    Uri? webPage,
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
      tab: tab ?? this.tab,
      pageShows: pageShows ?? this.pageShows,
      pageGoes: pageGoes,
      pageThreads: pageThreads ?? this.pageThreads,
      pagesOf: pagesOf,
      webPage: webPage ?? this.webPage,
      webFrom: webFrom,
    );
  }

  /// It listing [chat]'s pages in the Artifacts tab, in place of the page
  /// it held, given the window when [expanded].
  SidePanel _listing(ChatId chat, {required bool expanded}) => SidePanel(
    decision: decision,
    expanded: expanded,
    thread: thread,
    seenAtOpen: seenAtOpen,
    page: page,
    version: version,
    tab: PanelTab.artifacts,
    pageGoes: pageGoes,
    pagesOf: chat,
  );

  /// It without its page, which has gone, as [owner]'s: the chat's list it
  /// goes back to in its place ([pagesBackOf]), the one it was picked from
  /// or, in a chat's panel, that chat's however it opened (L62), else its
  /// decision, else nothing.
  SidePanel _withoutPage(Object? owner) {
    if (pagesBackOf(this, owner) case final chat?) {
      return _listing(chat, expanded: expanded);
    }
    if (decision == null) return const SidePanel();
    return SidePanel(
      decision: decision,
      expanded: expanded,
      thread: thread,
      seenAtOpen: seenAtOpen,
      page: page,
      version: version,
      pageGoes: pageGoes,
    );
  }

  /// It without its decision, which has gone: its page, a web page or the
  /// chat's list, else nothing.
  SidePanel _withoutDecision() {
    if (!hasArtifacts) return const SidePanel();
    return SidePanel(
      expanded: expanded,
      agentPage: agentPage,
      tab: PanelTab.artifacts,
      pageShows: pageShows,
      pageGoes: pageGoes,
      pageThreads: pageThreads,
      pagesOf: pagesOf,
      webPage: webPage,
      webFrom: webFrom,
    );
  }
}

/// What you're about to give a decision from its field (the decisions
/// page's `.dbar`; decisions-app.md, A37's answers): the options you
/// picked, your words, what a note pins to, and why the last didn't go.
@immutable
class DecisionField {
  const DecisionField({
    this.picked = const [],
    this.words = '',
    this.pin = 'q',
    this.refusal,
  });

  /// The options picked, by id, in the order you picked them.
  final List<String> picked;

  /// What you wrote, as you wrote it.
  final String words;

  /// What a note pins to: `q` for the question, an option's id, or a
  /// capture's name.
  final String pin;

  /// What the server said as it refused the last you gave, until you write,
  /// pick or give again.
  final String? refusal;

  DecisionField copyWith({
    List<String>? picked,
    String? words,
    String? pin,
    String? refusal,
  }) => DecisionField(
    picked: picked ?? this.picked,
    words: words ?? this.words,
    pin: pin ?? this.pin,
    refusal: refusal,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionField &&
      listEquals(other.picked, picked) &&
      other.words == words &&
      other.pin == pin &&
      other.refusal == refusal;

  @override
  int get hashCode => Object.hash(Object.hashAll(picked), words, pin, refusal);
}

/// What you're about to give decision [id], which each decision keeps while
/// the window runs, its panel closed or showing another too.
final decisionFieldProvider =
    NotifierProvider.family<DecisionFieldNotifier, DecisionField, DecisionId>(
      DecisionFieldNotifier.new,
    );

class DecisionFieldNotifier extends Notifier<DecisionField> {
  DecisionFieldNotifier(this.id);

  final DecisionId id;

  /// Whether the field asks for the keys the next time it shows, as a
  /// check's card's Note asks it to.
  var _keysAsked = false;

  @override
  DecisionField build() => const DecisionField();

  /// Picks [option], or unpicks it: of several, ticks or unticks it; of one,
  /// picks it in place of another, and a second pick unpicks it, so that the
  /// field can send a note again.
  void pick(String option, {required bool several}) {
    final picked = state.picked;
    state = state.copyWith(
      picked: picked.contains(option)
          ? [
              for (final each in picked)
                if (each != option) each,
            ]
          : several
          ? [...picked, option]
          : [option],
    );
  }

  /// Keeps [words] as what you wrote.
  void write(String words) {
    if (words == state.words) return;
    state = state.copyWith(words: words);
  }

  /// Pins the next note to [pin].
  void pinTo(String pin) => state = state.copyWith(pin: pin);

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
  /// the field holds: it clears at once, and comes back with the server's
  /// reason if it refuses.
  Future<void> give(
    Decision decision,
    DecisionView view, {
    bool done = false,
  }) async {
    final giving = givingOf(state, decision, view, done: done);
    if (giving == null) return;
    final given = state;
    state = const DecisionField();
    final backend = ref.read(backendProvider);
    try {
      await switch (giving) {
        DecisionGiving(note: true) => backend.noteDecision(
          id,
          version: view.version,
          pin: giving.pin,
          text: giving.words,
        ),
        _ => backend.answerDecision(
          id,
          version: view.version,
          options: giving.options,
          note: giving.words.isEmpty ? null : giving.words,
        ),
      };
    } on Refused catch (refused) {
      if (ref.mounted) _giveBack(given, refused.reason);
    } catch (error, stack) {
      if (ref.mounted) _giveBack(given, "the server didn't take it");
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while giving a decision your words'),
        ),
      );
    }
  }

  /// Puts back [given], what didn't go, with [reason]: its words ahead of
  /// what you wrote since, with a blank line between, and its pick and pin
  /// unless you made others since.
  void _giveBack(DecisionField given, String reason) {
    final since = state;
    state = DecisionField(
      picked: since.picked.isEmpty ? given.picked : since.picked,
      words: since.words.isEmpty
          ? given.words
          : '${given.words}\n\n${since.words}',
      pin: since.pin == 'q' ? given.pin : since.pin,
      refusal: reason,
    );
  }
}

/// What [field] gives [decision] at [view], as its button says it: an answer
/// of what you picked, your words going with it, a note of your words alone,
/// or, of several, an answer of none with neither; for a check, [done]
/// answers it, your words as its note. Null when there's nothing to give.
DecisionGiving? givingOf(
  DecisionField field,
  Decision decision,
  DecisionView view, {
  bool done = false,
}) {
  final words = field.words.trim();
  // In the decision's order, however they were picked.
  final picked = [
    for (final option in view.options)
      if (field.picked.contains(option.id)) option.id,
  ];
  return switch (decision.kind) {
    DecisionKind.check when done => DecisionGiving.answer(const [], words),
    DecisionKind.one || DecisionKind.several when picked.isNotEmpty =>
      DecisionGiving.answer(picked, words),
    _ when words.isNotEmpty => DecisionGiving.note(field.pin, words),
    DecisionKind.several => const DecisionGiving.answer([], ''),
    _ => null,
  };
}

/// What a decision's field gives: a note on [pin], or an answer of
/// [options], with [words], trimmed, which may be none for an answer.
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
/// find states; decisions-app.md, A38's answers 6 to 8): its tab, the topic
/// its chips narrow it to, what Find looks for and where, and the topics of
/// Settled you opened, closed or showed whole.
@immutable
class DecisionsShown {
  const DecisionsShown({
    this.tab = DecisionsTab.all,
    this.topic,
    this.find = '',
    this.everywhere = false,
    this.flipped = const {},
    this.whole = const {},
  });

  final DecisionsTab tab;

  /// The topic its chips narrow it to; null for every topic.
  final String? topic;

  /// What Find looks for, as you typed it; empty while it doesn't look.
  final String find;

  /// Whether Find looks in every project, not only the view's.
  final bool everywhere;

  /// The topics of Settled you opened or closed, against how they start:
  /// the newest topic open, the others closed.
  final Set<String> flipped;

  /// The topics of Settled that show every row, not only their three
  /// newest.
  final Set<String> whole;

  /// Whether Find looks for anything.
  bool get finding => find.trim().isNotEmpty;

  DecisionsShown copyWith({
    DecisionsTab? tab,
    String? Function()? topic,
    String? find,
    bool? everywhere,
    Set<String>? flipped,
    Set<String>? whole,
  }) => DecisionsShown(
    tab: tab ?? this.tab,
    topic: topic == null ? this.topic : topic(),
    find: find ?? this.find,
    everywhere: everywhere ?? this.everywhere,
    flipped: flipped ?? this.flipped,
    whole: whole ?? this.whole,
  );

  @override
  bool operator ==(Object other) =>
      other is DecisionsShown &&
      other.tab == tab &&
      other.topic == topic &&
      other.find == find &&
      other.everywhere == everywhere &&
      setEquals(other.flipped, flipped) &&
      setEquals(other.whole, whole);

  @override
  int get hashCode => Object.hash(
    tab,
    topic,
    find,
    everywhere,
    Object.hashAllUnordered(flipped),
    Object.hashAllUnordered(whole),
  );
}

/// What project [ProjectId]'s Decisions view shows, while it shows.
final decisionsShownProvider = NotifierProvider.autoDispose
    .family<DecisionsShownNotifier, DecisionsShown, ProjectId>(
      DecisionsShownNotifier.new,
    );

class DecisionsShownNotifier extends Notifier<DecisionsShown> {
  DecisionsShownNotifier(this.project);

  final ProjectId project;

  @override
  DecisionsShown build() => const DecisionsShown();

  void choose(DecisionsTab tab) => state = state.copyWith(tab: tab);

  /// Narrows the list to [topic], or widens it to every topic with null.
  void narrow(String? topic) => state = state.copyWith(topic: () => topic);

  /// Looks for [text] as you type it.
  void look(String text) => state = state.copyWith(find: text);

  /// Looks in every project, or in the view's alone.
  void lookEverywhere(bool everywhere) =>
      state = state.copyWith(everywhere: everywhere);

  /// Opens one of Settled's topics, or closes it.
  void flip(String topic) => state = state.copyWith(
    flipped: state.flipped.contains(topic)
        ? {...state.flipped}.difference({topic})
        : {...state.flipped, topic},
  );

  /// Shows every row of one of Settled's topics.
  void showWhole(String topic) =>
      state = state.copyWith(whole: {...state.whole, topic});
}

/// The decisions Find finds for a text in a project, or in every project
/// with null (decisions-app.md, A38's question on S46). A find the server
/// refuses fails it.
final foundDecisionsProvider = FutureProvider.autoDispose
    .family<List<DecisionMatch>, (String, ProjectId?)>(
      (ref, key) =>
          ref.watch(backendProvider).findDecisions(key.$1, project: key.$2),
      retry: (_, _) => null,
    );
