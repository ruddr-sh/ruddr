import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/decision.dart';
import '../model/pairing.dart';
import '../shell.dart' show Shell;
import '../shell/bring_in.dart';
import '../shell/chat_draws.dart' show OfChat;
import '../shell/chat_area.dart' show viewRise;
import '../shell/chat_models.dart';
import '../shell/decisions_state.dart';
import '../shell/files_state.dart';
import '../shell/first_minutes.dart'
    show FirstMinutesView, firstMinutesProvider;
import '../shell/input_while_shown.dart';
import '../shell/issue_linked.dart' show issueLinkedProvider;
import '../shell/issue_view.dart';
import '../shell/kept_views.dart';
import '../shell/menu_toast.dart' show menuToastProvider;
import '../shell/new_chat.dart';
import '../shell/open_chat.dart';
import '../shell/news.dart';
import '../shell/pages_state.dart';
import '../shell/pairing_state.dart';
import '../shell/project_work.dart' show CodeShows, codeShowsProvider;
import '../shell/phone_decision.dart';
import '../shell/quick_note.dart';
import '../shell/rail_state.dart';
import '../shell/status_bar.dart' show StartLineFoot;
import '../shell/roles_view.dart' show RolesAndTeams, rolesViewProvider;
import '../shell/theme_choice.dart' show themeSaidProvider;
import '../shell/thread_state.dart';
import '../shell/title_bar.dart';
import '../shell/window_frame.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/once_moved.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/system_bars.dart';
import '../widgets/zoom.dart';
import 'bring_in_screen.dart';
import 'chat_screen.dart';
import 'decision_screen.dart';
import 'emergency_screen.dart';
import 'file_screen.dart';
import 'home.dart';
import '../shell/web_page_pane.dart' show NewPageAsked, liveNewPageProvider;
import 'decision_history_screen.dart';
import 'issue_screen.dart';
import 'live_page_screen.dart';
import 'code_screen.dart';
import 'page_screen.dart';
import 'threads_screen.dart';
import 'pair_with_pc.dart';
import 'phone_page.dart';
import 'project_screen.dart';
import 'roles_screen.dart';

/// The window's content on the phone: Home, and the chat open over it, between
/// Android's status and navigation bars, on the page's ground, which runs
/// under the bars (see [SystemBars]). A desktop window as narrow as a phone
/// keeps its title bar above them.
///
/// Each screen spans the whole screen, bars and all, and keeps what it shows
/// between them ([BetweenBars]), so a menu's sheet over it spans the screen
/// too: its scrim under the status bar, its ground under the navigation bar.
///
/// What is open pushes its screen: a chat whose row you tap, or the new chat
/// that + opens, and over a chat its agent's screen, from Open screen on its
/// card. A member's chat comes over its coordinator's, which Back goes back
/// to. Over them, a chat's pages or its decisions, from its app bar's doors
/// (navigation.md, *The phone*), a page full screen, from its card, the
/// pages, or one of its questions, as the side panel holds them (L56), and
/// a live page on its own screen, from a link, an artifact's line or the
/// pages (A93). A
/// decision comes over all of them, from its row on Home, its card in its
/// chat (decisions-app.md, A39's answers), a page's list or the chat's
/// decisions, and what's under it takes nothing while it shows, nor what's
/// under a page or the chat's lists. Back, from the app bar's ← or
/// Android's, takes the top one off and closes it. A screen takes the
/// keyboard, clicks and taps only while what is open shows it, as the
/// desktop's chat area does, so one on its way out takes none, its menus and
/// sheets included, and a chat takes none while its agent's screen is asked
/// for or over it. Back gives the chat its keyboard again, if it had it as
/// the screen was asked for.
///
/// Every screen and sheet draws at [zoom] times its sizes, as the shell
/// page's phone does (app.css's `.ph-screen`), while Android's bars, and a
/// desktop window's title bar, keep theirs.
class PhoneShell extends ConsumerStatefulWidget {
  const PhoneShell({super.key});

  /// How many times their sizes the phone's screens draw: 7% bigger than
  /// first drawn, 15/14 of them (shell.md, *The phone's scale*).
  static const zoom = 15 / 14;

  @override
  ConsumerState<PhoneShell> createState() => _PhoneShellState();
}

/// Whether the phone rests on Pair with your PC, nothing over it (A387).
final _restsOnPairingProvider = Provider<bool>(
  (ref) =>
      ref.watch(appPairingProvider) == AppPairing.unpaired &&
      ref.watch(pairScreenProvider) == null,
);

class _PhoneShellState extends ConsumerState<PhoneShell> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // Resting on Pair with your PC, nothing over it, it tells its root
    // once what took it there has moved (A387): Scan or Type it slid out,
    // or Pair with your PC faded in as a reset took Home's place.
    ref.listenManual(
      _restsOnPairingProvider,
      (_, rests) => _restsOnPairing(rests),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _resting?.call();
    super.dispose();
  }

  /// Calls off the wait, once the phone rests on Pair with your PC, for what
  /// took it there to have moved ([onceMoved]): one that it rests no more
  /// before, or a newer one, tells nothing.
  VoidCallback? _resting;

  /// Tells the root, where it names one to tell ([pairingRestsProvider]),
  /// that the phone rests on Pair with your PC, once what took it there has
  /// moved ([onceMoved]): the last frame before the root gives way is Pair
  /// with your PC alone, as the next one's first is.
  void _restsOnPairing(bool rests) {
    _resting?.call();
    _resting = null;
    final rested = ref.read(pairingRestsProvider);
    if (!rests || rested == null) return;
    _resting = onceMoved(context, () {
      if (ref.read(_restsOnPairingProvider)) rested();
    });
  }

  static const _home = ValueKey(Home);

  /// Pair with your PC's Scan and Type it, over it while the phone keeps
  /// nothing, or over Home as Scan again opens Scan (A315).
  static const _scan = ValueKey(ScanScreen);
  static const _type = ValueKey(TypeItScreen);

  /// The agent's screen over its chat: one at most, as on the desktop.
  static const _screen = ValueKey(EmergencyScreen);

  /// Bring in, over Home (design page 17's phone).
  static const _bringIn = ValueKey(BringInScreen);

  /// Roles and teams over the new chat whose Role opened it, what it picks
  /// over it, and a role's instructions full screen over that (agents.md,
  /// *On the phone*).
  static const _roles = ValueKey(RolesScreen);
  static const _template = ValueKey(TemplateScreen);
  static const _instructions = ValueKey(RoleInstructionsScreen);

  /// A chat's pages, and a page full screen, over what opened them (L56);
  /// the pages from the chat's app bar's Pages.
  static const _pages = ValueKey(PagesScreen);
  static const _page = ValueKey(PageScreen);

  /// A chat's code, a file of its Files over it, and a review over it
  /// (A156).
  static const _code = ValueKey(ChatCodeScreen);
  static const _codeFile = ValueKey((ChatCodeScreen, FilesFileScreen));
  static const _review = ValueKey(ReviewScreen);

  /// A chat's live page on its own screen, over the chat's pages (A93).
  static const _web = ValueKey(LivePageScreen);

  /// A new page asked for alone in a chat, on its own screen, over the
  /// chat's pages or the chat (A114).
  static const _newPage = ValueKey(NewPageAsked);

  /// A chat's decisions, from its app bar's Decisions (navigation.md, *The
  /// phone*).
  static const _decisions = ValueKey(DecisionsScreen);

  /// A chat's threads, from its app bar's Threads (threads.md, *The
  /// phone*).
  static const _threads = ValueKey(ThreadsScreen);

  /// One of the open project's views, from its row in Projects.
  static const _project = ValueKey(ProjectScreen);

  /// A file of its Code's Files, over the tree it was picked from (A118).
  static const _file = ValueKey(FilesFileScreen);

  /// An issue, over its project's view, or over the chat whose agent linked
  /// it, its threads too (A473).
  static const _issue = ValueKey(IssueScreen);

  /// A decision's history over it, from History in its ⋮, and a version
  /// over that, from Show (A114).
  static const _history = ValueKey(DecisionHistoryScreen);
  static const _version = ValueKey(DecisionVersionScreen);

  /// The chats shown as it last built, by what each is known by, the one on
  /// top last, with the page each showed in.
  var _shown = <Object?, PhonePage>{};

  /// The chats Back took off, still sliding out, by what each is known by.
  final _going = <Object?, PhonePage>{};

  /// The chats left last, whose screens stay in the stack, hidden where they
  /// stand (A131), each in the page it showed in.
  final _kept = KeptChats();
  final _keptPages = <Object?, PhonePage>{};

  /// Each chat's screen as it was built last, which comes again, so that
  /// none of it is built anew (A131).
  final _screens = <Object?, ChatScreen>{};

  ChatScreen _screenOf(Object? known, ChatId chat) => switch (_screens[known]) {
    final last? when last.chat == chat && last.draft == null => last,
    _ => _screens[known] = ChatScreen(known: known, chat: chat),
  };

  /// The model of each kept chat as its screen left it, by what the chat is
  /// known by.
  final _models = <Object?, (ChatId, ChatModel?)>{};

  /// Whether the chat known by [known] has a model that draws other than
  /// the one its screen left ([ChatModel.drawsAs]).
  bool _moved(Object? known) {
    final left = _models[known];
    if (left == null) return true;
    final (chat, was) = left;
    final now = ref.read(chatModelsProvider)[chat];
    return was == null || now == null
        ? !identical(was, now)
        : !now.drawsAs(was);
  }

  /// How many times each chat's screen was drawn anew, which its page's key
  /// carries, so that one drawn anew is a page of its own.
  final _drawn = <Object?, int>{};

  /// How many times each chat's screen came back from where it was kept,
  /// or from sliding out ([ChatVisit]).
  final _visits = <Object?, int>{};

  /// [screen], the screen of the chat known by [known], in its visit.
  Widget _visiting(Object? known, Widget screen) =>
      ChatVisit(visit: _visits[known] ?? 0, child: screen);

  /// The key of the page of the chat known by [known].
  _ChatPageKey _pageKey(Object? known) =>
      _ChatPageKey((known, _drawn[known] ?? 0));

  /// Each chat of [showing] whose screen is kept from a model that moved
  /// since, as a working agent's does, is drawn anew from it, as any chat
  /// opens, so that nothing in it changes after its first frame (A131).
  /// Each that comes back into sight, from where it was kept, sliding out,
  /// or from under its member's chat as Back takes that off, begins a
  /// visit ([ChatVisit]; A396).
  void _comeBack(Map<Object?, ChatId> showing) {
    final top = showing.keys.lastOrNull;
    for (final known in showing.keys) {
      if (_shown.containsKey(known)) {
        // From under its member's chat, it comes back as it stood, what
        // was opened in it folding, as a kept one does (A396).
        if (known == top && _shown.keys.last != known) {
          _visits[known] = (_visits[known] ?? 0) + 1;
        }
        continue;
      }
      if (!_keptPages.containsKey(known) && !_going.containsKey(known)) {
        continue;
      }
      // It comes back as it stood, what was opened in it folding (A396).
      _visits[known] = (_visits[known] ?? 0) + 1;
      if (!_moved(known)) continue;
      _keptPages.remove(known);
      _going.remove(known);
      _screens.remove(known);
      _drawn[known] = (_drawn[known] ?? 0) + 1;
    }
  }

  /// Keeps the chats [shown] no longer shows, the last of them showed on
  /// top: one Back took off, showing what's under it, slides out first; one
  /// another took the place of, at once. [opened] is what's open now, and
  /// [chats] the chat of each shown.
  void _keep(
    Map<Object?, PhonePage> shown, {
    required Map<Object?, ChatId> chats,
    required Object? opened,
  }) {
    final top = _shown.keys.lastOrNull;
    for (final MapEntry(key: known, value: page) in _shown.entries) {
      if (shown.containsKey(known)) continue;
      if (_chats[known] case final chat?) {
        _models[known] = (chat, ref.read(chatModelsProvider)[chat]);
      }
      if (known == top && (opened == null || _shown.containsKey(opened))) {
        _going[known] = page.hide(
          slides: true,
          onHidden: () => setState(() => _gone(known)),
        );
      } else {
        _kept.leaves(known);
        _keptPages[known] = page.hide(slides: false);
      }
    }
    for (final known in shown.keys) {
      _kept.shows(known);
      _keptPages.remove(known);
      _going.remove(known);
    }
    final listed = {
      for (final chat in ref.read(chatsProvider).value ?? const <Chat>[])
        _keyOf(chat),
    };
    // A screen kept hidden whose chat's model moved, as a working agent's
    // does, goes: the chat opens anew from it.
    _keptPages.removeWhere(
      (known, _) =>
          !_kept.keeps(known) || !listed.contains(known) || _moved(known),
    );
    bool held(Object? known) =>
        shown.containsKey(known) ||
        _going.containsKey(known) ||
        _keptPages.containsKey(known);
    _screens.removeWhere((known, _) => !held(known));
    _models.removeWhere((known, _) => !held(known));
    _visits.removeWhere((known, _) => !held(known));
    _shown = shown;
    _chats = chats;
  }

  /// The chat of each shown, by what it is known by.
  var _chats = <Object?, ChatId>{};

  /// [known]'s screen has slid out of sight: it is kept, hidden where it
  /// stands, now under what shows.
  void _gone(Object? known) {
    final page = _going.remove(known);
    if (page == null) return;
    _kept.leaves(known);
    _keptPages[known] = page.hide(slides: false);
    _keptPages.removeWhere((known, _) => !_kept.keeps(known));
  }

  Object? _keyOf(Chat chat) => ref.read(chatKeysProvider)[chat.id] ?? chat.id;

  /// Whether Back that nothing in the app takes leaves it, as Android's does.
  bool _leavesApp() => defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context) {
    final frame = ref.watch(windowFrameProvider);
    // What follows is kept from the start in a root whose readers of its
    // backend run, never an unpaired phone's (A382's map, §4, row 7; A387).
    if (ref.watch(rootReadsProvider)) {
      // Each chat's Allow?s and stops are kept from the start, whether or
      // not its chat is open as they come and go.
      ref.listen(attentionsProvider, (_, _) {});
      // The server hears as you see a chat and stop seeing it, from the
      // start.
      ref.listen(chatSeenProvider, (_, _) {});
      // And the pages, from the start, as a page's question opens its page
      // (L56).
      ref.listen(agentPagesProvider, (_, _) {});
    }
    // In a desktop window narrowed to its frame, the theme Ctrl+Shift+L
    // turned to, said by the app's one toast, its sun or moon before it,
    // as no foot stands under every screen (navigation.md, *Ctrl+Shift+L
    // turns the theme*; the coordinator on A371, B): the desktop's frame
    // says it at its status bar's start alone.
    ref.listen(themeSaidProvider, (_, said) {
      if (said == null) return;
      ref
          .read(menuToastProvider.notifier)
          .show(
            said.words,
            glyph: said.glyph(MediaQuery.platformBrightnessOf(context)),
          );
    });
    // A phone that keeps nothing opens on Pair with your PC in Home's
    // place, needing no sign-in (A315).
    final stand = ref.watch(appPairingProvider);
    // A phone its PC unpaired leaves every place it stood in over Home, so
    // that pairing again, with that PC or another, opens on Home alone, as
    // a new phone's does (A315).
    ref.listen(appPairingProvider, (_, stand) {
      if (stand == AppPairing.unpaired) _leaveAll();
    });
    final pairing = ref.watch(pairScreenProvider);
    final draft = ref.watch(newChatProvider);
    // Which chat is open, and whose member it is: its screen reads the rest.
    final chat = ref.watch(
      openChatProvider.select(
        (chat) =>
            chat == null ? null : (id: chat.id, coordinator: chat.coordinator),
      ),
    );
    final keys = ref.watch(chatKeysProvider);
    final screen = ref.watch(openScreenProvider);
    final decision = ref.watch(phoneDecisionProvider);
    final history = switch (ref.watch(phoneHistoryProvider)) {
      final history? when history.id == decision => history,
      _ => null,
    };
    final view = ref.watch(openPageProvider);
    // The project whose Code's Files has a file open over its tree.
    final FilesOf? filed = switch (view) {
      (final project, ProjectPage.code)
          when ref.watch(codeShowsProvider(project.id)) == CodeShows.files &&
              ref.watch(
                    filesPlaceProvider((
                      project: project.id,
                      chat: null,
                    )).select((place) => place.file),
                  ) !=
                  null =>
        (project: project.id, chat: null),
      _ => null,
    };
    final bringing = ref.watch(
      bringInProvider.select((shown) => shown != null),
    );
    // Roles and teams, and how deep in it you are.
    final roles = ref.watch(rolesViewProvider.select(_rolesLevel));
    final panel = ref.watch(sidePanelProvider);
    final page = panel.pageShown;
    final web = panel.webShown;
    // An issue, over its project's view, or, where its agent linked it, over
    // its chat: what opens over that one goes back to it alone (A473).
    final issue = ref.watch(phoneIssueProvider);
    final linked = issue?.linked ?? false;
    // A review, or one the server is opening, where it will stand (A132),
    // over its chat's code, as Code holds them (A156), or over the issue its
    // agent linked.
    final review = panel.reviewPageShown;
    final reviewing = panel.reviewAsked;
    final coded = panel.shows == PanelKind.code && !linked
        ? panel.code.of
        : null;
    // The chat's own Files, whose file stands over its Code door's tree as
    // the project's stands over Code's (A156).
    final codeFiles = coded == null
        ? null
        : ref.watch(_codeFilesProvider(coded));
    final codeFiled =
        codeFiles != null &&
            panel.codeFilesShown == coded &&
            ref.watch(
                  filesPlaceProvider(codeFiles).select((place) => place.file),
                ) !=
                null
        ? codeFiles
        : null;
    final newPage = newPageOn(panel);
    // Over the chat's pages from + in their head, else over the chat.
    final newOverPages = ref.watch(
      liveNewPageProvider.select((asked) => asked?.overPages ?? false),
    );
    // A page, or a live page, stands over its chat's pages, which Back goes
    // up to however it opened (navigation.md, *‹ goes up one level*; A79):
    // the list it was picked from, or else the chat's ([pagesBackOf]); over
    // a project's Pages, picked from them, or an issue the chat's agent
    // linked, over those alone (A473).
    final owner = ref.watch(panelOwnerProvider);
    final pages = newPage != null
        ? (newOverPages ? newPage : null)
        : page == null && web == null
        ? pagesListedOn(panel)
        : linked
        ? null
        : _overProjectPages(panel, owner)
        ? null
        : pagesBackOf(
            panel,
            owner,
            pageChat: page == null
                ? null
                : ref.watch(agentPageProvider(page))?.chat,
          );
    final listed = decisionsListedOn(panel);
    // The chat's threads stay under the issue opened from a link in them,
    // whatever opens over it.
    final threaded = linked ? panel.threadsOf : panel.threadsShown;
    final palette = Palette.of(context);
    // What's under a decision takes nothing while it shows, nor what's
    // under an issue, a page or a chat's lists.
    bool undecided(WidgetRef ref) => ref.read(phoneDecisionProvider) == null;
    bool uncovered(WidgetRef ref) {
      final panel = ref.read(sidePanelProvider);
      return undecided(ref) &&
          ref.read(phoneIssueProvider) == null &&
          pagesListedOn(panel) == null &&
          decisionsListedOn(panel) == null &&
          panel.threadsShown == null &&
          panel.pageShown == null &&
          panel.webShown == null &&
          panel.reviewAsked == null &&
          panel.reviewPageShown == null &&
          panel.codeShown == null &&
          newPageOn(panel) == null;
    }

    // A new chat keeps its key once it starts, so its chat carries on in
    // the screen it opened in.
    final open = switch ((draft, chat)) {
      (final draft?, _) => (
        known: draft.key,
        screen: ChatScreen(known: draft.key, chat: draft.chat.id, draft: draft),
      ),
      (null, final chat?) => (
        known: keys[chat.id] ?? chat.id,
        screen: _screenOf(keys[chat.id] ?? chat.id, chat.id),
      ),
      (null, null) => null,
    };
    // The open chat's agent's screen, over it.
    final screenOver = draft == null && chat != null && screen == chat.id;
    // What stands over the open chat as a screen of its own covers its
    // thread, which you don't see then (round 2 of design page 2, rlist 4
    // and 5; A67b's review): its agent's screen, a project's view, its
    // pages, a page, an issue or a decision. A member's chat covers its
    // coordinator's.
    final chatCovered =
        roles != null ||
        screenOver ||
        view != null ||
        issue != null ||
        pages != null ||
        listed != null ||
        page != null ||
        review != null ||
        reviewing != null ||
        coded != null ||
        web != null ||
        newPage != null ||
        decision != null;
    // A member's chat comes over its coordinator's, when the window has it.
    final under = switch ((draft, chat?.coordinator)) {
      (null, final coordinator?)
          when ref.watch(
            chatsProvider.select(
              (chats) =>
                  chats.value?.any((each) => each.id == coordinator) ?? false,
            ),
          ) =>
        coordinator,
      _ => null,
    };
    // The chats shown, by what each is known by, the one on top last.
    final showing = <Object?, ChatId>{
      keys[under] ?? under: ?under,
      if (open != null && draft == null && chat != null) open.known: chat.id,
    };
    _comeBack(showing);
    final underPage = under == null
        ? null
        : PhonePage(
            key: _pageKey(keys[under] ?? under),
            duration: Motion.of(context).long,
            onBack: _closed,
            child: BetweenBars(
              // It takes nothing while its member's chat is over it, and as
              // much as any chat once Back shows it.
              child: InputWhileShown(
                shows: (ref) =>
                    uncovered(ref) && chatAreaShows(ref, keys[under] ?? under),
                child: _KeyboardBack(
                  child: ThreadCover(
                    covered: true,
                    child: _visiting(
                      keys[under] ?? under,
                      _screenOf(keys[under] ?? under, under),
                    ),
                  ),
                ),
              ),
            ),
          );
    final openPage = open == null
        ? null
        : PhonePage(
            key: _pageKey(open.known),
            duration: Motion.of(context).long,
            // A new chat's goes as Back takes it off; a chat's is kept.
            onBack: draft == null ? _closed : null,
            child: BetweenBars(
              // Nothing typed or tapped reaches its chat once it leaves: with
              // Back, for another chat or a new one, for its agent's screen,
              // as its chat goes from the list, or as it takes its new chat's
              // key.
              child: InputWhileShown(
                shows: (ref) =>
                    uncovered(ref) && chatAreaShows(ref, open.known),
                child: _KeyboardBack(
                  child: ThreadCover(
                    covered: chatCovered,
                    child: _visiting(open.known, open.screen),
                  ),
                ),
              ),
            ),
          );
    _keep(
      {
        if (under != null && underPage != null) keys[under] ?? under: underPage,
        if (open != null && openPage != null && draft == null)
          open.known: openPage,
      },
      chats: showing,
      opened: open?.known,
    );
    return ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (frame != null) TitleBar(frame: frame),
          Expanded(
            child: Zoom(
              factor: PhoneShell.zoom,
              child: NavigatorPopHandler<void>(
                // Back on Home, over the chats kept hidden in the stack
                // (A131), leaves the app, as it did over Home alone.
                onPopWithResult: (_) async {
                  final taken =
                      await _navigator.currentState?.maybePop() ?? false;
                  if (!taken && _leavesApp()) {
                    unawaited(SystemNavigator.pop());
                  }
                },
                child: Navigator(
                  key: _navigator,
                  pages: [
                    PhonePage(
                      key: _home,
                      child: BetweenBars(child: _HomeOrFirst(stand: stand)),
                    ),
                    if (bringing)
                      PhonePage(
                        key: _bringIn,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                ref.read(bringInProvider) != null,
                            child: const BringInScreen(),
                          ),
                        ),
                      ),
                    // The chats left last, hidden where they stand
                    // (A131).
                    for (final known in _kept.left.reversed) ?_keptPages[known],
                    ?underPage,
                    ?openPage,
                    // Those Back took off, sliding out over what shows.
                    ..._going.values,
                    if (roles != null)
                      PhonePage(
                        key: _roles,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while what it picked or a decision is over
                          // it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                _rolesLevel(ref.read(rolesViewProvider)) ==
                                    _RolesLevel.lists,
                            child: const RolesScreen(),
                          ),
                        ),
                      ),
                    if (roles == _RolesLevel.picked ||
                        roles == _RolesLevel.instructions)
                      PhonePage(
                        key: _template,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while its instructions or a decision are
                          // over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                _rolesLevel(ref.read(rolesViewProvider)) ==
                                    _RolesLevel.picked,
                            child: const TemplateScreen(),
                          ),
                        ),
                      ),
                    if (roles == _RolesLevel.instructions)
                      PhonePage(
                        key: _instructions,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back or
                          // Done, or while a decision is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                _rolesLevel(ref.read(rolesViewProvider)) ==
                                    _RolesLevel.instructions,
                            child: const RoleInstructionsScreen(),
                          ),
                        ),
                      ),
                    if (chat != null && screenOver)
                      PhonePage(
                        key: _screen,
                        duration: Motion.of(context).long,
                        // Its chat carries on under it, so what arrives
                        // there meanwhile is there in full as Back takes the
                        // screen off, and opens in no more.
                        opaque: false,
                        child: BetweenBars(
                          // No key or tap reaches its agent once it leaves:
                          // with Back, for another chat or a new one, or as
                          // its chat goes from the list.
                          child: InputWhileShown(
                            shows: (ref) =>
                                uncovered(ref) &&
                                chatAreaShows(
                                  ref,
                                  keys[chat.id] ?? chat.id,
                                  screen: true,
                                ),
                            child: OfChat(
                              chat: chat.id,
                              builder: (context, chat) => EmergencyScreen(
                                known: keys[chat.id] ?? chat.id,
                                chat: chat,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (view case (final project, final shown))
                      PhonePage(
                        key: _project,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // for a chat or a new one, or while a decision
                          // or a page is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                uncovered(ref) &&
                                !_fileOver(ref, (
                                  project: project.id,
                                  chat: null,
                                )) &&
                                switch (ref.read(openPageProvider)) {
                                  (final open, final page) =>
                                    open.id == project.id && page == shown,
                                  null => false,
                                },
                            child: ProjectScreen(
                              key: ValueKey((project.id, shown)),
                              project: project,
                              page: shown,
                            ),
                          ),
                        ),
                      ),
                    if (filed != null)
                      PhonePage(
                        key: _file,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision or a page is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                uncovered(ref) && _fileOver(ref, filed),
                            child: FilesFileScreen(files: filed),
                          ),
                        ),
                      ),
                    if (pages != null)
                      PhonePage(
                        key: _pages,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a page or a live page is over it.
                          child: InputWhileShown(
                            shows: (ref) {
                              final panel = ref.read(sidePanelProvider);
                              return undecided(ref) &&
                                  panel.pageShown == null &&
                                  panel.webShown == null &&
                                  newPageOn(panel) == null &&
                                  pagesListedOn(panel) == pages;
                            },
                            child: PagesScreen(chat: pages),
                          ),
                        ),
                      ),
                    if (listed != null)
                      PhonePage(
                        key: _decisions,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                decisionsListedOn(
                                      ref.read(sidePanelProvider),
                                    ) ==
                                    listed,
                            child: DecisionsScreen(chat: listed),
                          ),
                        ),
                      ),
                    if (threaded != null)
                      PhonePage(
                        key: _threads,
                        duration: Motion.of(context).long,
                        // Its chat carries on under it, as under its
                        // agent's screen: what a thread opening or closing
                        // there marks in its messages comes and goes as it
                        // does, and what arrives meanwhile is there in
                        // full as Back takes the screen off.
                        opaque: false,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while an issue its agent linked is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                ref.read(phoneIssueProvider) == null &&
                                ref.read(sidePanelProvider).threadsShown ==
                                    threaded,
                            child: ThreadsScreen(chat: threaded),
                          ),
                        ),
                      ),
                    if (issue case (:final project, :final opened, linked: _))
                      PhonePage(
                        key: _issue,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision, a review or a live page is
                          // over it.
                          child: InputWhileShown(
                            shows: (ref) {
                              final panel = ref.read(sidePanelProvider);
                              final shown = ref.read(phoneIssueProvider);
                              return undecided(ref) &&
                                  shown?.project.id == project.id &&
                                  shown?.opened.number == opened.number &&
                                  panel.pageShown == null &&
                                  panel.webShown == null &&
                                  panel.codeShown == null &&
                                  panel.reviewAsked == null &&
                                  panel.reviewPageShown == null;
                            },
                            child: IssueScreen(
                              key: ValueKey((project.id, opened.number)),
                              project: project,
                              opened: opened,
                              onBack: _closeIssue,
                            ),
                          ),
                        ),
                      ),
                    if (page != null)
                      PhonePage(
                        key: _page,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a question is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                ref.read(sidePanelProvider).pageShown == page,
                            child: PageScreen(page: page),
                          ),
                        ),
                      ),
                    if (coded != null)
                      PhonePage(
                        key: _code,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a file or a review is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                ref.read(sidePanelProvider).codeShown ==
                                    coded &&
                                (codeFiles == null ||
                                    !_fileOver(ref, codeFiles)),
                            child: ChatCodeScreen(chat: coded),
                          ),
                        ),
                      ),
                    if (codeFiled != null)
                      PhonePage(
                        key: _codeFile,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) && _fileOver(ref, codeFiled),
                            child: FilesFileScreen(files: codeFiled),
                          ),
                        ),
                      ),
                    if (review != null || reviewing != null)
                      PhonePage(
                        key: _review,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a question is over it.
                          child: InputWhileShown(
                            shows: (ref) {
                              final shown = ref.read(sidePanelProvider);
                              return undecided(ref) &&
                                  shown.reviewPageShown == review &&
                                  shown.reviewAsked == reviewing;
                            },
                            // A review on its way, until it takes its
                            // place, on the same screen.
                            child: switch ((review, reviewing)) {
                              (final review?, _) => ReviewScreen(
                                review: review,
                              ),
                              (null, ReviewAsked(:final chat)) =>
                                ReviewOnItsWayScreen(chat: chat),
                              (null, null) => const SizedBox.shrink(),
                            },
                          ),
                        ),
                      ),
                    if (web != null)
                      PhonePage(
                        key: _web,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a decision is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                ref.read(sidePanelProvider).webShown != null,
                            child: LivePageScreen(chat: panel.webFrom),
                          ),
                        ),
                      ),
                    if (newPage != null)
                      PhonePage(
                        key: _newPage,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // as its page opens, or while a decision is
                          // over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                undecided(ref) &&
                                newPageOn(ref.read(sidePanelProvider)) ==
                                    newPage,
                            child: LivePageScreen(chat: newPage, alone: true),
                          ),
                        ),
                      ),
                    if (decision != null)
                      PhonePage(
                        // Another decision slides in over it, as answering
                        // passes on to the next (design page 2's round 2).
                        key: _DecisionKey(decision),
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back.
                          child: InputWhileShown(
                            shows: (ref) =>
                                ref.read(phoneDecisionProvider) == decision &&
                                ref.read(phoneHistoryProvider) == null,
                            child: DecisionScreen(
                              key: ValueKey(decision),
                              id: decision,
                            ),
                          ),
                        ),
                      ),
                    if (history != null)
                      PhonePage(
                        key: _history,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while a version is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
                                ref.read(phoneHistoryProvider) == history &&
                                history.version == null,
                            child: DecisionHistoryScreen(id: history.id),
                          ),
                        ),
                      ),
                    if (history case (:final id, version: final version?))
                      PhonePage(
                        key: _version,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back.
                          child: InputWhileShown(
                            shows: (ref) =>
                                ref.read(phoneHistoryProvider) == history,
                            child: DecisionVersionScreen(
                              key: ValueKey((id, version)),
                              id: id,
                              version: version,
                            ),
                          ),
                        ),
                      ),
                    if (pairing == PairScreen.scan)
                      PhonePage(
                        key: _scan,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          ground: ScanScreen.ground,
                          // Nothing reaches it once it leaves, with Back,
                          // for Type it, or as the phone pairs.
                          child: InputWhileShown(
                            shows: (ref) =>
                                ref.read(pairScreenProvider) == PairScreen.scan,
                            child: const ScanScreen(),
                          ),
                        ),
                      ),
                    if (pairing == PairScreen.type)
                      PhonePage(
                        key: _type,
                        duration: Motion.of(context).long,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or as the phone pairs.
                          child: InputWhileShown(
                            shows: (ref) =>
                                ref.read(pairScreenProvider) == PairScreen.type,
                            child: const TypeItScreen(),
                          ),
                        ),
                      ),
                  ],
                  onDidRemovePage: _closed,
                ),
              ),
            ),
          ),
          // On a desktop, the window's start line, at its foot under
          // whatever shows, as the status bar holds it in the wide frame:
          // Start the WSL, a step on its way, a failure (A401). A phone
          // has none.
          if (frame != null)
            const Zoom(factor: Shell.zoom, child: StartLineFoot()),
          // A desktop window as narrow as the phone's frame keeps the note
          // dialog, which Ctrl+Shift+N opens at the window's bottom right
          // with no button for it (navigation.md, *Doors, menus and keys*,
          // rule 5). The phone has none (shell.md, *A note from
          // anywhere*).
          if (!ref.watch(onPhoneProvider))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: const QuickNoteCorner(),
            ),
        ],
      ),
    );
  }

  /// Leaves every place over Home: a decision, a new page, a new chat, a
  /// chat, a project's view, Bring in, Roles and teams, and Home's panel.
  /// A chat's panel stays as it was left, for the chat to open on (A54).
  void _leaveAll() {
    // The sheet or the question open over them goes too, as Machine's, which
    // Unpair was asked from (S574), each as it closes.
    _navigator.currentState?.popUntil((route) => route is! PopupRoute);
    ref.read(phoneDecisionProvider.notifier).close();
    ref.read(liveNewPageProvider.notifier).close();
    ref.read(newChatProvider.notifier).leave();
    ref.read(openChatIdProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
    ref.read(bringInProvider.notifier).leave();
    ref.read(rolesViewProvider.notifier).leave();
    ref.read(sidePanelProvider.notifier).close();
  }

  /// Closes the issue that shows, back to its project's view or to the chat
  /// whose agent linked it (A473).
  void _closeIssue() {
    switch (ref.read(phoneIssueProvider)) {
      case (project: _, opened: _, linked: true):
        ref.read(issueLinkedProvider.notifier).back();
      case (:final project, opened: _, linked: false):
        ref.read(issueOpenedProvider(project.id).notifier).back();
      case null:
    }
  }

  /// Back took [page] off, up one level (navigation.md, *‹ goes up one
  /// level*; A79): what it showed closes, the agent's screen back to its
  /// chat, an issue back to its list or its chat, a new page back to what it
  /// stood over, as Escape puts it away, a decision's version back to its history and its history back to it,
  /// a member's chat back to its coordinator's under it, a decision
  /// back to the chat's decisions under it, a page or a live page back to
  /// the chat's pages ([pagesBackOf]), or else to what opened it, an issue
  /// the chat's agent linked or a project's Pages among them ([_overProjectPages]), as the chat's pages
  /// and its decisions go back to their chat, and a chat so that Home holds
  /// none open.
  void _closed(Page<Object?> page) {
    if (page.key == _home) return;
    if (page.key == _scan || page.key == _type) {
      // Back, from either: what's under it shows. One that Type it took
      // the place of, or a pairing closed, left already.
      final shown = switch (ref.read(pairScreenProvider)) {
        PairScreen.scan => _scan,
        PairScreen.type => _type,
        null => null,
      };
      if (page.key == shown) ref.read(pairScreenProvider.notifier).leave();
      return;
    }
    // A chat's screen kept hidden, which went from the stack as it was
    // kept no longer.
    if (page is PhonePage && page.hidden) return;
    if (page.key == _bringIn) {
      ref.read(bringInProvider.notifier).leave();
      return;
    }
    if (page.key == _roles) {
      ref.read(rolesViewProvider.notifier).leave();
      return;
    }
    if (page.key == _template) {
      ref.read(rolesViewProvider.notifier).up();
      return;
    }
    if (page.key == _instructions) {
      ref.read(rolesViewProvider.notifier).stopEditing();
      return;
    }
    if (page.key == _history || page.key == _version) {
      ref.read(phoneHistoryProvider.notifier).up();
      return;
    }
    if (page.key is _DecisionKey) {
      ref.read(phoneDecisionProvider.notifier).close();
      return;
    }
    if (page.key == _newPage) {
      ref.read(liveNewPageProvider.notifier).close();
      return;
    }
    if (page.key == _decisions || page.key == _threads || page.key == _code) {
      ref.read(sidePanelProvider.notifier).close();
      return;
    }
    // A review goes back to its chat's code, or to what opened it.
    if (page.key == _review) {
      ref.read(sidePanelProvider.notifier).leave();
      return;
    }
    if (page.key == _project) {
      ref.read(railProvider.notifier).leavePage();
      return;
    }
    if (page.key == _issue) return _closeIssue();
    if (page.key == _file) {
      if (ref.read(openPageProvider) case (final project, _)) {
        ref
            .read(
              filesPlaceProvider((project: project.id, chat: null)).notifier,
            )
            .closeFile();
      }
      return;
    }
    if (page.key == _codeFile) {
      if (ref.read(sidePanelProvider).code.of case final chat?) {
        if (ref.read(_codeFilesProvider(chat)) case final files?) {
          ref.read(filesPlaceProvider(files).notifier).closeFile();
        }
      }
      return;
    }
    if (page.key == _page || page.key == _web || page.key == _pages) {
      final panel = ref.read(sidePanelProvider.notifier);
      if (page.key == _pages ||
          _overProjectPages(
            ref.read(sidePanelProvider),
            ref.read(panelOwnerProvider),
          ) ||
          !panel.backToPages()) {
        panel.close();
      }
      return;
    }
    final chat = ref.read(openChatProvider);
    final keys = ref.read(chatKeysProvider);
    final coordinator = chat?.coordinator;
    if (page.key == _screen) {
      ref.read(openScreenProvider.notifier).close();
    } else if (ref.read(newChatProvider) != null) {
      ref.read(newChatProvider.notifier).leave();
    } else if (chat != null &&
        coordinator != null &&
        page.key == _pageKey(keys[chat.id] ?? chat.id) &&
        (ref.read(chatsProvider).value ?? const []).any(
          (each) => each.id == coordinator,
        )) {
      ref.read(openChatIdProvider.notifier).open(coordinator);
    } else {
      ref.read(openChatIdProvider.notifier).close();
    }
  }
}

/// How deep in Roles and teams the phone is, as [shown] holds it: its
/// lists, what they picked over them, or a role's instructions over that;
/// none while it's closed.
enum _RolesLevel { lists, picked, instructions }

_RolesLevel? _rolesLevel(RolesAndTeams? shown) => switch (shown) {
  null => null,
  RolesAndTeams(picked: null) => _RolesLevel.lists,
  RolesAndTeams(editing: true) => _RolesLevel.instructions,
  _ => _RolesLevel.picked,
};

/// Whether [files] show a file over their tree (A118), as read when
/// asked: the project's Code's while it shows its Files, or a chat's Code
/// door's while it does (A156).
bool _fileOver(WidgetRef ref, FilesOf files) =>
    switch (files) {
      (:final project, chat: null) =>
        ref.read(codeShowsProvider(project)) == CodeShows.files,
      (project: _, :final chat?) =>
        ref.read(sidePanelProvider).codeFilesShown == chat,
    } &&
    ref.read(filesPlaceProvider(files)).file != null;

/// Chat [ChatId]'s own Files, in its project, for its Code door (A156);
/// null for a chat of no project's.
final _codeFilesProvider = Provider.autoDispose.family<FilesOf?, ChatId>(
  (ref, chat) => switch (ref.watch(
    chatsProvider.select(
      (chats) =>
          chats.value?.where((each) => each.id == chat).firstOrNull?.projectId,
    ),
  )) {
    final project? => (project: project, chat: chat),
    null => null,
  },
);

/// Whether the page or live page in [panel] stands over a project's Pages,
/// [owner], as picked from them, or over its Code, as a row of its work
/// opened it (A115): Back goes up to that list, which looks as a chat's
/// Pages does, with none of its chat's between, so that it lands on Pages
/// or Code once (L154). The desktop's bar still goes back to the chat's
/// pages in its panel, beside the project's Pages ([pagesBackOf]).
bool _overProjectPages(SidePanel panel, Object? owner) =>
    panel.pagesOf == null &&
    owner is (Object?, ProjectPage) &&
    (owner.$2 == ProjectPage.pages || owner.$2 == ProjectPage.code);

/// The page of a chat's screen, by what the chat is known by and how many
/// times its screen was drawn anew (A131).
class _ChatPageKey extends ValueKey<(Object?, int)> {
  const _ChatPageKey(super.value);
}

/// The page of decision [value] over what opened it: one at most.
class _DecisionKey extends ValueKey<DecisionId> {
  const _DecisionKey(super.value);
}

/// [child], a chat's screen under its gate ([InputWhileShown]), whose
/// keyboard comes back as the gate opens again, as Back takes its agent's
/// screen off it: what in it had the keyboard as the gate closed has it
/// again, unless the gate closes once more before it can.
class _KeyboardBack extends HookWidget {
  const _KeyboardBack({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final within = useFocusNode(
      debugLabel: 'Keyboard back',
      canRequestFocus: false,
      skipTraversal: true,
    );
    final gate = context
        .getInheritedWidgetOfExactType<PointerGateScope>()
        ?.gate;
    useEffect(() {
      if (gate == null) return null;
      FocusNode? had;
      void moved() {
        if (!gate.open) {
          // The keyboard goes only once the work at hand is done, so what
          // had it still has it now.
          had = within.hasFocus ? FocusManager.instance.primaryFocus : null;
          return;
        }
        final back = had;
        had = null;
        if (back == null) return;
        // Once that work is done, as what opened the gate may close it again
        // first, as a chat does that closes its screen on its way to Home:
        // then the gate keeps the keyboard from it.
        scheduleMicrotask(() {
          if (back.context?.mounted ?? false) back.requestFocus();
        });
      }

      gate.addListener(moved);
      return () => gate.removeListener(moved);
    }, [gate]);
    return Focus.withExternalFocusNode(
      focusNode: within,
      includeSemantics: false,
      child: child,
    );
  }
}

/// Home, or Pair with your PC in its place while the phone keeps nothing
/// (A315), or a desktop's first minutes while a stop isn't done, in a
/// window narrowed to the phone's frame (A401; startup.md, *The first
/// minutes*), what you open standing over them and its way back leading to
/// them again: another view, which fades in from below as the phone pairs
/// or the first minutes end, and from above as a reset takes it back to
/// Pair with your PC; the one that goes only fades (motion.md, *Another
/// view fades in*). While its keychain is read, as it starts, it shows
/// none, and the first comes at once.
class _HomeOrFirst extends ConsumerStatefulWidget {
  const _HomeOrFirst({required this.stand});

  /// Where the phone stands with its pairing.
  final AppPairing stand;

  @override
  ConsumerState<_HomeOrFirst> createState() => _HomeOrFirstState();
}

class _HomeOrFirstState extends ConsumerState<_HomeOrFirst> {
  /// Whether the view that shows came at once: the first, once the
  /// keychain was read.
  var _atOnce = true;

  @override
  void didUpdateWidget(_HomeOrFirst oldWidget) {
    super.didUpdateWidget(oldWidget);
    _atOnce = oldWidget.stand == AppPairing.reading;
  }

  @override
  Widget build(BuildContext context) {
    final unpaired = widget.stand == AppPairing.unpaired;
    final first = ref.watch(firstMinutesProvider);
    final Widget view = switch (widget.stand) {
      AppPairing.reading => const SizedBox.expand(
        key: ValueKey(AppPairing.reading),
      ),
      AppPairing.unpaired => InputWhileShown(
        key: const ValueKey(PairWithPcScreen),
        // Nothing reaches it while Scan or Type it is over it.
        shows: (ref) => ref.read(pairScreenProvider) == null,
        child: const PairWithPcScreen(),
      ),
      _ when first != null => FirstMinutesView(
        key: const ValueKey(FirstMinutesView),
        minutes: first,
      ),
      _ => const Home(key: ValueKey(Home)),
    };
    return AnimatedSwitcher(
      duration: _atOnce ? Duration.zero : Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(
              0,
              child.key != view.key
                  ? 0
                  : unpaired
                  ? -viewRise
                  : viewRise,
            ),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: view,
    );
  }
}
