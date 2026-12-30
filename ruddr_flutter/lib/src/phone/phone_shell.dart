import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show HitTestResult, RenderBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart'
    show PredictiveBackEvent, SwipeEdge, SystemNavigator;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/background_opened.dart' show RunOf;
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/pairing.dart';
import '../model/project.dart';
import '../shell.dart' show Shell;
import '../shell/bring_in.dart';
import '../shell/chat_area.dart' show viewRise;
import '../shell/chat_draws.dart' show OfChat;
import '../shell/chat_models.dart';
import '../shell/decisions_state.dart' show askedOn;
import '../shell/files_state.dart';
import '../shell/first_minutes.dart'
    show FirstMinutesView, firstMinutesProvider;
import '../shell/in_turn.dart';
import '../shell/input_while_shown.dart';
import '../shell/kept_views.dart';
import '../shell/menu_toast.dart' show menuToastProvider;
import '../shell/new_chat.dart';
import '../shell/on_its_way.dart' show FacePlace, WaitsFor, readingOf, waitOf;
import '../shell/open_item.dart' show openHome;
import '../shell/news.dart';
import '../shell/pairing_state.dart';
import '../shell/phone_line.dart';
import '../shell/quick_note.dart';
import '../shell/rail_state.dart';
import '../shell/status_bar.dart' show StartLineFoot;
import '../shell/roles_view.dart' show RolesAndTeams, rolesViewProvider;
import '../shell/theme_choice.dart' show themeSaidProvider;
import '../shell/thread_state.dart';
import '../shell/title_bar.dart';
import '../shell/trail.dart';
import '../shell/window_frame.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/escape_order.dart';
import '../widgets/lent_keys.dart';
import '../widgets/on_top.dart';
import '../widgets/once_moved.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/swiped_back.dart';
import '../widgets/system_bars.dart';
import '../widgets/wheel_glide.dart' show jumpThenGlide;
import '../widgets/zoom.dart';
import 'bring_in_screen.dart';
import 'chat_screen.dart';
import 'decision_screen.dart';
import 'emergency_screen.dart';
import 'file_screen.dart';
import 'home.dart';
import 'decision_history_screen.dart';
import 'issue_screen.dart';
import 'live_page_screen.dart';
import 'code_screen.dart';
import 'page_screen.dart';
import 'find_screen.dart';
import 'threads_screen.dart';
import 'pair_with_pc.dart';
import 'phone_page.dart';
import 'project_screen.dart';
import 'run_screen.dart';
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
/// Its screens are the phone's line ([phoneLineProvider]; navigation.md, *One
/// history holds where you came from*; A521): each thing you open, a chat, a
/// project's view, an issue, a page, a site, a decision or a list of a
/// chat's, slides in over the screen you opened it from, and Back, from the
/// app bar's ← or Android's, takes it off and shows that one as you left it.
/// What's under the one that shows takes nothing. A screen takes the
/// keyboard, clicks and taps only while it's the one that shows, as the
/// desktop's chat area does, so one on its way out takes none, its menus and
/// sheets included. Back gives the chat its keyboard again, if it had it as
/// what stood over it was asked for.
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

/// The chat what shows is of, its thread or anything over it, and whether
/// the list holds it; null for what's of none.
final _chatShownProvider = Provider<(ChatId?, {bool listed})>((ref) {
  final chat = switch (ref.watch(phoneTopProvider.select((top) => top.owner))) {
    final ChatId id => id,
    _ => null,
  };
  return (
    chat,
    listed: ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.any((each) => each.id == chat) ?? false,
      ),
    ),
  );
});

/// The sheets, questions and pictures open over the phone's screens,
/// wherever each stands in the stack, the last to open last.
class _Over extends NavigatorObserver {
  final open = <PopupRoute<Object?>>[];

  @override
  void didPush(Route<Object?> route, Route<Object?>? previousRoute) {
    if (route is PopupRoute) open.add(route);
  }

  @override
  void didPop(Route<Object?> route, Route<Object?>? previousRoute) =>
      open.remove(route);

  @override
  void didRemove(Route<Object?> route, Route<Object?>? previousRoute) =>
      open.remove(route);
}

class _PhoneShellState extends ConsumerState<PhoneShell>
    with WidgetsBindingObserver
    implements PhoneFrameShell {
  final _navigator = GlobalKey<NavigatorState>();
  final _lists = <ScrollableState>{};
  final _over = _Over();

  static bool get _onIPhone => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _frame.comes(this);
    // On the phone, Escape is its Back, of a keyboard attached to it (A660):
    // what nothing that opened since takes comes here, the first to join.
    if (ref.read(onPhoneProvider)) {
      _leaveEscapes = EscapeOrder.join(() {
        goesBack();
        return true;
      });
    }
    // Resting on Pair with your PC, nothing over it, it tells its root
    // once what took it there has moved (A387): Scan or Type it slid out,
    // or Pair with your PC faded in as a reset took Home's place.
    ref.listenManual(
      _restsOnPairingProvider,
      (_, rests) => _restsOnPairing(rests),
      fireImmediately: true,
    );
  }

  /// What says that the window has the phone's frame, while this stands.
  late final _frame = ref.read(phoneFrameProvider);

  /// Leaves Escape's order; none on the desktop.
  VoidCallback? _leaveEscapes;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _frame.goes(this);
    _leaveEscapes?.call();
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

  /// Bring in, over Home (design page 17's phone).
  static const _bringIn = ValueKey(BringInScreen);

  /// Roles and teams over the new chat whose Role opened it, what it picks
  /// over it, and a role's instructions full screen over that (agents.md,
  /// *On the phone*).
  static const _roles = ValueKey(RolesScreen);
  static const _template = ValueKey(TemplateScreen);
  static const _instructions = ValueKey(RoleInstructionsScreen);

  /// How many of the screens under the one that shows stay built, hidden
  /// and still, each as you left it; one further down is drawn anew as Back
  /// reaches it, where its view keeps its place.
  static const _built = 6;

  /// The key of each screen's page in the line, for as long as it stands
  /// there: a review's is the one it was on its way in.
  final _keys = <Place, PhonePlaceKey>{};

  /// Each screen's page as it was built last, which comes again while it
  /// stands further down than right under the one that shows, so that news
  /// of what it shows builds nothing there.
  final _pages = <Place, PhonePage>{};

  /// Each screen's content, the same as long as it stands in the line.
  final _screenAt = <Place, Widget>{};

  /// The places of the line as it was built last, the one on top last.
  var _line = const <Place>[];

  /// The chat sliding out over its Find's list, which it stood over at one
  /// that found, on its way under it (A550); null for none.
  Place? _sinks;

  /// Which time each place was last opened again from further down the line
  /// ([PhonePage.comes]), and how many there were.
  final _comes = <Place, int>{};
  var _again = 0;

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

  /// Keeps the chats [shown] no longer shows: one that [left], which Back
  /// took off, showing what's under it, slides out first; any other goes at
  /// once. [chats] has the chat of each shown.
  void _keep(
    Map<Object?, PhonePage> shown, {
    required Map<Object?, ChatId> chats,
    required Object? left,
  }) {
    for (final MapEntry(key: known, value: page) in _shown.entries) {
      if (shown.containsKey(known)) continue;
      if (_chats[known] case final chat?) {
        _models[known] = (chat, ref.read(chatModelsProvider)[chat]);
      }
      if (known == left) {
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
    _sinks = null;
    final page = _going.remove(known);
    if (page == null) return;
    _kept.leaves(known);
    _keptPages[known] = page.hide(slides: false);
    _keptPages.removeWhere((known, _) => !_kept.keeps(known));
  }

  Object? _keyOf(Chat chat) => ref.read(chatKeysProvider)[chat.id] ?? chat.id;

  /// Whether Back that nothing in the app takes leaves it, as Android's does.
  bool _leavesApp() => defaultTargetPlatform == TargetPlatform.android;

  bool _noticeList(ScrollMetricsNotification notice) {
    final origin = notice.context;
    if (notice.metrics.axis == Axis.vertical &&
        origin.findAncestorWidgetOfExactType<EditableText>() == null) {
      if (Scrollable.maybeOf(origin) case final list?
          when Scrollable.maybeOf(list.context, axis: Axis.vertical) == null) {
        _lists
          ..removeWhere((list) => !list.mounted)
          ..add(list);
      }
    }
    return false;
  }

  @override
  void handleStatusBarTap() {
    if (!_onIPhone || ModalRoute.of(context)?.isCurrent == false) return;
    final route = _shows;
    if (route == null) return;
    _lists.removeWhere((list) => !list.mounted);
    ScrollableState? primary;
    for (final list in _lists) {
      if (ModalRoute.of(list.context) != route) continue;
      final viewport = list.position.context.notificationContext
          ?.findRenderObject();
      if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) {
        continue;
      }
      // Lists in the same route can be kept under its current content too.
      final hit = HitTestResult();
      WidgetsBinding.instance.hitTestInView(
        hit,
        viewport.localToGlobal(viewport.size.center(Offset.zero)),
        View.of(context).viewId,
      );
      if (!hit.path.any((entry) => entry.target == viewport)) continue;
      if (primary == null ||
          list.position.viewportDimension >
              primary.position.viewportDimension) {
        primary = list;
      }
    }
    if (primary == null) return;
    if (StatusBarScroll.actionOf(primary.context) case final toTop?) {
      toTop();
      return;
    }
    final position = primary.position;
    final top = position.axisDirection == AxisDirection.up
        ? position.maxScrollExtent
        : position.minScrollExtent;
    if (position.pixels == top) return;
    unawaited(jumpThenGlide(position, top, Motion.of(primary.context).medium));
  }

  /// The system's Back: a sheet or a question over the screens closes, or the
  /// screen that shows goes back ([PhoneRoute.back]), never one still sliding
  /// out over them ([PhoneRoute.shows]; A563). On Home, it leaves the app.
  void _back() {
    final navigator = _navigator.currentState;
    if (navigator == null) return;
    switch (_shows) {
      case final PhoneRoute screen:
        if (!screen.back(closesFind: true) && _leavesApp()) {
          unawaited(SystemNavigator.pop());
        }
      case final over? when over.isCurrent:
        unawaited(navigator.maybePop());
      // Under a screen that still slides out, it goes from there, as a sheet
      // does from under another.
      case final over? when over.popDisposition == RoutePopDisposition.doNotPop:
        over.onPopInvokedWithResult(false, null);
      case final over?:
        navigator.removeRoute(over);
      case null:
    }
  }

  /// Back by a key, as the system's: a picture whole over the shell itself
  /// closes, or a menu or sheet of the window's own, as Keys'; else [_back].
  /// Nothing on Home, which the system's would leave Ruddr from.
  @override
  void goesBack() {
    final window = Navigator.of(context);
    if (_topOf(window) is PopupRoute) {
      unawaited(window.maybePop());
    } else if (_takesBack()) {
      _back();
    }
  }

  /// What shows, which Back acts on: a sheet or a question open over the
  /// screens, or the screen that shows, never one still sliding out over it.
  Route<Object?>? get _shows => switch (_topOf(_navigator.currentState)) {
    final PhoneRoute screen => screen.shows,
    final over => over,
  };

  /// What stands on top of [navigator]'s stack, which this takes nothing off.
  static Route<Object?>? _topOf(NavigatorState? navigator) {
    Route<Object?>? top;
    navigator?.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }

  /// What Android's swipe back moves, from when it starts until the finger
  /// lets go, and where the finger came down.
  SwipedBack? _swiped;
  var _swipedFrom = Offset.zero;

  /// Android's swipe back starts: it moves what Back would take off, a sheet
  /// or the screen that shows, over the one that comes back (A587). Where Back
  /// does anything else, as closing a question or a Find ([ScreenFind]) or a
  /// step back inside a screen, and with the phone's animations off, nothing
  /// moves, and Back goes as the finger lets go, as the buttons' does.
  @override
  bool handleStartBackGesture(PredictiveBackEvent event) {
    final touch = event.touchOffset;
    if (touch == null || event.isButtonEvent || !_leavesApp()) return false;
    // A picture whole stands over the shell itself.
    if (_topOf(Navigator.of(context)) is PopupRoute) return false;
    final swiped = switch (_shows) {
      final PhoneRoute screen => screen.swiped,
      final SwipedBack sheet when sheet.takesSwipe => sheet,
      _ => null,
    };
    if (swiped == null) return false;
    _swiped = swiped..swipeTakes(left: event.swipeEdge == SwipeEdge.left);
    _swipedFrom = touch;
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent event) {
    final touch = event.touchOffset;
    _swiped?.swipeFollows(
      across: event.progress,
      down: touch == null
          ? 0
          : (touch - _swipedFrom).dy /
                MediaQuery.devicePixelRatioOf(context) /
                PhoneShell.zoom,
    );
  }

  @override
  void handleCancelBackGesture() {
    _swiped?.swipeStays();
    _swiped = null;
  }

  @override
  void handleCommitBackGesture() {
    final swiped = _swiped;
    _swiped = null;
    // What left meanwhile, as its chat was deleted, leaves nothing to go back
    // from.
    if (swiped != null && swiped.swipeHolds) _back();
  }

  /// Whether Back does something here: on Home it leaves the app, though the
  /// chats kept hidden stand in the stack (A131).
  bool _takesBack() => switch (_shows) {
    final PhoneRoute screen =>
      screen.popDisposition != RoutePopDisposition.bubble,
    final over => over != null,
  };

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
    final keys = ref.watch(chatKeysProvider);
    final bringing = ref.watch(
      bringInProvider.select((shown) => shown != null),
    );
    // Roles and teams, and how deep in it you are.
    final roles = ref.watch(rolesViewProvider.select(_rolesLevel));
    final palette = Palette.of(context);
    final duration = Motion.of(context).long;
    // The line, Home first and the screen that shows on top, those far down
    // it left out.
    final top = ref.watch(phoneTopProvider.select((top) => top.place));
    final under = ref.watch(phoneUnderProvider).all;
    // The chat at one its Find found, which Back takes off Find's list,
    // slides out over it, and stands under it again once it's out.
    if (_line case [
      ...,
      final list,
      final chat,
    ] when top == list && top == (PlaceKind.find, chat.$2)) {
      _sinks = chat;
    } else if (top != (PlaceKind.find, _sinks?.$2)) {
      _sinks = null;
    }
    final line = [
      for (final (at, step) in under.indexed)
        if (at > 0 && at >= under.length - _built && step.place != _sinks)
          step.place,
      if (top != homePlace) top,
    ];
    // What shows of a chat goes as its chat is deleted, as Back takes it off.
    ref.listen(_chatShownProvider, (was, now) {
      if (now case (
        final chat?,
        listed: false,
      ) when was?.$1 == chat && was!.listed) {
        ref.read(phoneLineProvider.notifier).deleted(chat);
      }
    });
    // So does an issue, once its project reads another repository.
    ref.listen(phoneTopProvider.select((top) => top.place), (was, now) {
      if (was?.$1 == PlaceKind.issue && now.$1 == PlaceKind.view) {
        ref.read(phoneLineProvider.notifier).went(was!);
      }
    });
    // And what shows of a project, its view or what stands over it, once
    // that's deleted (A631): else another project's would show by itself.
    ref.listen(
      phoneTopProvider.select((top) => (place: top.place, owner: top.owner)),
      (was, now) {
        if (was?.owner case (final ProjectId project, ProjectPage _)
            when now.place != was!.place &&
                switch (ref.read(projectsProvider).value) {
                  final listed? => listed.every((each) => each.id != project),
                  null => false,
                }) {
          ref.read(phoneLineProvider.notifier).went(was.place);
        }
      },
    );
    final asked = _line.lastOrNull;
    // What takes its place on the screen that showed, in place of sliding in
    // over it: a review, on the one it was on its way in, and a question's
    // page, on the question's own, as the lists bring it ([SidePanels]).
    bool takesItsPlace(Place place) => switch ((asked, place)) {
      ((PlaceKind.reviewAsked, _), (PlaceKind.review, _)) => true,
      (
        (PlaceKind.decision, final DecisionId question),
        (PlaceKind.page || PlaceKind.review, final PageId page),
      ) =>
        !line.contains(asked) && askedOn(ref.read, question).page == page,
      _ => false,
    };
    for (final place in line) {
      _keys[place] ??=
          (takesItsPlace(place) ? _keys.remove(asked) : null) ??
          PhonePlaceKey(place.$1);
    }
    // A place opened again comes to the top over what showed, where Back
    // takes that off.
    if (top != asked && _line.contains(top) && line.contains(asked)) {
      _comes[top] = ++_again;
    }
    // Each chat of the line that's listed: its screen reads the rest.
    bool listed(ChatId id) => ref.watch(
      chatsProvider.select(
        (chats) => chats.value?.any((each) => each.id == id) ?? false,
      ),
    );
    final chats = <Place, ChatId>{
      for (final place in line)
        if (place case (PlaceKind.chat, final ChatId id) when listed(id))
          place: id,
    };
    // Whether the list of them hasn't been read yet, as while Ruddr starts.
    // As the phone kept it, it tells nothing of a chat it hasn't (A619).
    final unread =
        stand != AppPairing.unpaired &&
        !(ref.watch(serverToldProvider(KeptList.chats)) &&
            ref.watch(chatsProvider.select((chats) => chats.hasValue)));
    // Those further down than right under the top stay as they were drawn.
    bool nearTop(int at) => at >= line.length - 2;
    // A new chat keeps its key once it starts, so its chat carries on in
    // the screen it opened in.
    Object? knownAt(Place place) => switch (place) {
      (PlaceKind.chat, final ChatId id) => keys[id] ?? id,
      (_, final key) => key,
    };
    final showing = <Object?, ChatId>{
      for (final MapEntry(key: place, value: chat) in chats.entries)
        knownAt(place): chat,
    };
    _comeBack(showing);
    final pages = <Place, PhonePage>{};
    for (final (at, place) in line.indexed) {
      final kept = nearTop(at) ? null : _pages[place];
      final page =
          kept ??
          switch (place) {
            (PlaceKind.newChat, _) when draft != null => _chatPage(
              place,
              known: draft.key,
              screen: ChatScreen(
                known: draft.key,
                chat: draft.chat.id,
                draft: draft,
              ),
              covered: roles != null,
              duration: duration,
              // It goes as Back takes it off, where a chat's is kept.
              kept: false,
            ),
            (PlaceKind.chat, _) => switch (chats[place]) {
              final chat? => _chatPage(
                place,
                known: knownAt(place),
                screen: _screenOf(knownAt(place), chat),
                covered: roles != null || place != top,
                duration: duration,
              ),
              // It isn't listed yet. One you just opened is on its way there
              // until the list is read, with ← to what it opened over: an
              // iPhone's swipe and ← have a screen to take off, as Android's
              // Back does. One that Back came to shows Home meanwhile (A586).
              null
                  when unread &&
                      place == top &&
                      (!_line.contains(place) || _pages.containsKey(place)) =>
                PhonePage(
                  key: _pageKey(knownAt(place)),
                  duration: duration,
                  comes: _comes[place] ?? 0,
                  onBack: _closed,
                  child: const BetweenBars(child: _ChatOnItsWay()),
                ),
              null => null,
            },
            _ => _pageAt(place, duration: duration),
          };
      if (page != null) pages[place] = page;
    }
    _keep(
      {for (final place in chats.keys) knownAt(place): ?pages[place]},
      chats: showing,
      left: _line.isNotEmpty && (top == homePlace || _line.contains(top))
          ? knownAt(_line.last)
          : null,
    );
    _pages
      ..clear()
      ..addAll(pages);
    _keys.removeWhere((place, _) => !line.contains(place));
    _comes.removeWhere((place, _) => !line.contains(place));
    _screenAt.removeWhere((place, _) => !line.contains(place));
    _line = line;
    final shell = ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (frame != null) TitleBar(frame: frame),
          Expanded(
            child: Zoom(
              factor: PhoneShell.zoom,
              child: _TakesBack(
                takes: _takesBack,
                onBack: _back,
                child: Navigator(
                  key: _navigator,
                  observers: [_over],
                  pages: [
                    PhonePage(
                      key: _home,
                      // While what you opened waits for the list to have it,
                      // as a chat a notification opened at a start, Back goes
                      // back from that, and never out of the app (A586).
                      child: PopScope(
                        canPop: top == homePlace || pages.containsKey(top),
                        onPopInvokedWithResult: (popped, _) {
                          if (popped) return;
                          ref.read(phoneLineProvider.notifier).back();
                        },
                        child: BetweenBars(child: _HomeOrFirst(stand: stand)),
                      ),
                    ),
                    if (bringing)
                      PhonePage(
                        key: _bringIn,
                        duration: Motion.of(context).long,
                        onBack: _closed,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back.
                          child: InputWhileShown(
                            shows: (ref) => ref.read(bringInProvider) != null,
                            child: const BringInScreen(),
                          ),
                        ),
                      ),
                    // The chats left last, hidden where they stand
                    // (A131).
                    for (final known in _kept.left.reversed) ?_keptPages[known],
                    ...pages.values,
                    // Those Back took off, sliding out over what shows, the
                    // one that left first over the ones that were under it.
                    ..._going.values.toList().reversed,
                    if (roles != null)
                      PhonePage(
                        key: _roles,
                        duration: Motion.of(context).long,
                        onBack: _closed,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while what it picked is over it.
                          child: InputWhileShown(
                            shows: (ref) =>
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
                        onBack: _closed,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back,
                          // or while its instructions are over it.
                          child: InputWhileShown(
                            shows: (ref) =>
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
                        onBack: _closed,
                        child: BetweenBars(
                          // Nothing reaches it once it leaves, with Back or
                          // Done.
                          child: InputWhileShown(
                            shows: (ref) =>
                                _rolesLevel(ref.read(rolesViewProvider)) ==
                                _RolesLevel.instructions,
                            child: const RoleInstructionsScreen(),
                          ),
                        ),
                      ),
                    if (pairing == PairScreen.scan)
                      PhonePage(
                        key: _scan,
                        duration: Motion.of(context).long,
                        onBack: _closed,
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
                        onBack: _closed,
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
    return _onIPhone
        ? NotificationListener<ScrollMetricsNotification>(
            onNotification: _noticeList,
            child: shell,
          )
        : shell;
  }

  /// Leaves every place over Home ([openHome]).
  void _leaveAll() {
    // The sheet or the question open over them goes too, as Machine's, which
    // Unpair was asked from (S574).
    _closeOver();
    openHome(ref);
  }

  /// What a notification opens takes the place of what stood open over the
  /// screens ([PhoneFrame.closeOver]): Scan or Type it too, as Back closes
  /// them.
  @override
  void closesOver() {
    _closeOver();
    if (ref.read(pairScreenProvider) == null) return;
    ref.read(pairScreenProvider.notifier).leave();
  }

  /// Closes each sheet, question and picture open over a screen: what shows
  /// as it closes, and what's under another screen, or slides out there, at
  /// once. A picture opened whole stands over the shell itself.
  void _closeOver() {
    Navigator.of(context).popUntil((route) => route is! PopupRoute);
    for (final over in _over.open.reversed.toList()) {
      if (over.isCurrent) {
        over.navigator!.pop();
      } else {
        over.navigator!.removeRoute(over);
      }
    }
  }

  /// The page of the chat known by [known], at [place] in the line: its
  /// [screen], its thread [covered] while anything stands over it. A chat's
  /// is [kept] once Back takes it off (A131).
  PhonePage _chatPage(
    Place place, {
    required Object? known,
    required ChatScreen screen,
    required bool covered,
    required Duration duration,
    bool kept = true,
  }) => PhonePage(
    key: _pageKey(known),
    duration: duration,
    comes: _comes[place] ?? 0,
    kept: kept,
    onBack: _closed,
    // A new chat has nothing to wait for.
    opens: screen.draft == null ? ref.read(turnsProvider)?.open : null,
    child: BetweenBars(
      // Nothing typed or tapped reaches its chat once it leaves, however it
      // does, or while another screen stands over it.
      child: InputWhileShown(
        shows: (ref) {
          final (kind, _) = ref.read(phoneTopProvider).place;
          return (kind == PlaceKind.chat || kind == PlaceKind.newChat) &&
              chatAreaShows(ref, known);
        },
        child: _KeyboardBack(
          child: ThreadCover(
            covered: covered,
            inTurn: true,
            child: _visiting(known, screen),
          ),
        ),
      ),
    ),
  );

  /// The page of any other screen of the line, at [place].
  PhonePage _pageAt(Place place, {required Duration duration}) => PhonePage(
    key: _keys[place]!,
    duration: duration,
    comes: _comes[place] ?? 0,
    onBack: _closed,
    // A chat carries on under its agent's screen, and under its threads:
    // what arrives there meanwhile, and what a thread opening or closing
    // marks in its messages, is there in full as Back takes the screen
    // off.
    opaque: place.$1 != PlaceKind.agentScreen && place.$1 != PlaceKind.threads,
    // A face that waits in it stays as another takes its place there.
    child: _screenAt[place] ??= FacePlace(
      child: BetweenBars(
        // Nothing reaches it once it leaves, or while another screen stands
        // over it. Before the list has its chat, as after a notification with
        // no connection, its ← goes back (A586); once that's deleted, it
        // leaves by itself.
        child: InputWhileShown(
          shows: (ref) => ref.read(phoneTopProvider).place == place,
          child: StandsAt(
            place: place,
            child: _screenFor(ref.read(phoneTopProvider), place),
          ),
        ),
      ),
    ),
  );

  /// What shows at [place] in the line, [top] the screen that shows.
  Widget _screenFor(PhoneStep top, Place place) {
    PhoneStep step() => top.place == place
        ? top
        : ref
              .read(phoneUnderProvider)
              .all
              .firstWhere((step) => step.place == place);
    return switch (place) {
      (PlaceKind.agentScreen, final ChatId id) => OfChat(
        chat: id,
        builder: (context, chat) => EmergencyScreen(
          known: ref.read(chatKeysProvider)[id] ?? id,
          chat: chat,
        ),
      ),
      (PlaceKind.view, (final ProjectId id, final ProjectPage page)) =>
        _OfProject(
          project: id,
          builder: (project) => ProjectScreen(project: project, page: page),
        ),
      (PlaceKind.issue, (final ProjectId id, _)) => _OfProject(
        project: id,
        builder: (project) => IssueScreen(
          project: project,
          opened: step().issue,
          onBack: ref.read(phoneLineProvider.notifier).back,
        ),
      ),
      (PlaceKind.file, final FilesOf files) => FilesFileScreen(files: files),
      (PlaceKind.pages, final ChatId chat) => PagesScreen(chat: chat),
      (PlaceKind.decisions, final ChatId chat) => DecisionsScreen(chat: chat),
      (PlaceKind.threads, final ChatId chat) => ThreadsScreen(chat: chat),
      (PlaceKind.find, final ChatId chat) => FindScreen(chat: chat),
      (PlaceKind.subagent || PlaceKind.command, final RunOf run) => RunScreen(
        run: run,
        command: place.$1 == PlaceKind.command,
      ),
      (PlaceKind.code, final ChatId chat) => ChatCodeScreen(chat: chat),
      (PlaceKind.page, final PageId page) => PageScreen(page: page),
      (PlaceKind.site, final chat) => LivePageScreen(chat: chat as ChatId?),
      (PlaceKind.newPage, final ChatId chat) => LivePageScreen(
        chat: chat,
        alone: true,
      ),
      (PlaceKind.decision, final DecisionId id) => DecisionScreen(id: id),
      (PlaceKind.history, final DecisionId id) => DecisionHistoryScreen(id: id),
      (PlaceKind.version, (final DecisionId id, final int version)) =>
        DecisionVersionScreen(id: id, version: version),
      (PlaceKind.review, final PageId review) => ReviewScreen(review: review),
      (PlaceKind.reviewAsked, _) => ReviewOnItsWayScreen(
        chat: step().panel.reviewShown,
        asked: step().panel.reviewAsked,
      ),
      _ => const SizedBox.shrink(),
    };
  }

  /// Back took [page] off: one of the line's, for the screen under it as you
  /// left it ([PhoneLine.back]); Bring in, Roles and teams or a way to pair,
  /// for what it stood over.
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
    // One that went by itself, as another took its place, isn't Back's.
    final top = ref.read(phoneTopProvider).place;
    final shown = switch (top) {
      (PlaceKind.chat, final ChatId id) => _pageKey(
        ref.read(chatKeysProvider)[id] ?? id,
      ),
      (PlaceKind.newChat, final key) => _pageKey(key),
      _ => _keys[top],
    };
    if (page.key == shown) ref.read(phoneLineProvider.notifier).back();
  }
}

/// [child], the phone's navigator, whose Back is [onBack] while it [takes]
/// it, and the system's otherwise, which on Android shows what's behind the
/// app as you swipe (A587). As Flutter's `NavigatorPopHandler`, but for the
/// navigator's own word: it takes a chat kept hidden over Home for a screen
/// to go back from.
class _TakesBack extends StatefulWidget {
  const _TakesBack({
    required this.takes,
    required this.onBack,
    required this.child,
  });

  final bool Function() takes;
  final VoidCallback onBack;
  final Widget child;

  @override
  State<_TakesBack> createState() => _TakesBackState();
}

class _TakesBackState extends State<_TakesBack> {
  var _takes = false;

  /// Asks again, as what stands in the navigator may have moved.
  void _ask() {
    if (!mounted) return;
    final takes = widget.takes();
    if (takes != _takes) setState(() => _takes = takes);
  }

  @override
  Widget build(BuildContext context) {
    SchedulerBinding.instance.addPostFrameCallback((_) => _ask());
    return PopScope(
      canPop: !_takes,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onBack();
      },
      child: NotificationListener<NavigationNotification>(
        onNotification: (_) {
          _ask();
          return true;
        },
        // A picture opened whole stands over the navigator itself.
        child: OnTop(child: widget.child),
      ),
    );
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

/// The page of a screen of the line's, [kind] of it, for one time it stands
/// there: opened again as it slides out, it's another.
class PhonePlaceKey extends UniqueKey {
  PhonePlaceKey(this.kind);

  final PlaceKind kind;
}

/// What [builder] builds of project [project], as the list has it.
class _OfProject extends ConsumerWidget {
  const _OfProject({required this.project, required this.builder});

  final ProjectId project;
  final Widget Function(Project project) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(
      projectsProvider.select(
        (projects) =>
            projects.value?.where((each) => each.id == project).firstOrNull,
      ),
    );
    return row == null ? const SizedBox.shrink() : builder(row);
  }
}

/// The page of a chat's screen, by what the chat is known by and how many
/// times its screen was drawn anew (A131).
class _ChatPageKey extends ValueKey<(Object?, int)> {
  const _ChatPageKey(super.value);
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
          LentKeys.give(back);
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

/// The chat you opened, until the list is read and has it, as one a
/// notification opened as it started Ruddr (A614): ←, and Ruddr's face where
/// the chat will stand, once that has taken a while (loading.md). The chat
/// takes its place as the list has it. The list as the phone kept it, which
/// hasn't the chat, isn't read yet for this (A619).
class _ChatOnItsWay extends ConsumerWidget {
  const _ChatOnItsWay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final told = ref.watch(serverToldProvider(KeptList.chats));
    return ListScreen(
      title: '',
      detail: null,
      child: WaitsFor(
        wait: waitOf(
          told
              ? ref.watch(chatsProvider.select(readingOf))
              : const AsyncLoading<void>(),
          reading: 'Reading your chats',
          failed: "Couldn't read your chats",
          again: () => ref.invalidate(chatsProvider),
        ),
        builder: (_) => const SizedBox.expand(),
      ),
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
