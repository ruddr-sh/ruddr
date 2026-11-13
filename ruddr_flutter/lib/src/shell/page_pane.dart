import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show ValueListenable, clampDouble, listEquals, mapEquals, setEquals;
import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerPanZoomUpdateEvent,
        PointerScrollEvent,
        PointerSignalEvent,
        kLongPressTimeout,
        kTouchSlop;
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/page_changes.dart';
import '../phone/app_bar.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/line_box.dart';
import '../widgets/popover.dart' show SheetGrab, SheetSwipe;
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'composer.dart' show BoxLook, BoxSend, MessageBox;
import 'decision_seen.dart';
import 'decision_thread.dart';
import 'decision_text.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'message_text.dart';
import 'open_item.dart';
import 'page_web.dart';
import 'pages_state.dart';
import 'phone_decision.dart';
import 'queue_link.dart';
import 'side_panel.dart';
import 'side_widths.dart';
import 'thread_landing.dart';
import 'time.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// A page its agent draws, under the side panel's Pages (decisions.md,
/// *A page in the app*; the decisions page's group 4): its bar, with its
/// topic, its version, what changed since you looked and Seen, Threads and
/// Note, and back to its chat's list once picked from it (design page 9,
/// *The chat's pages*); and the page itself, its latest version, with the
/// app's layer on it. Docked beside the chat, the page is laid out at the
/// panel's own width (L46). Given the window, a margin stands beside the
/// page, coming in from the panel's end as it grows (design page 9, L47):
/// each open question and note whose element shows at the page's state a
/// card level with it, in page order, pushed down rather than overlapping,
/// and moving with the page as it scrolls; Threads brings the list over the
/// page, which names them all. A note's card is its thread, one whole at a
/// time: the focused one, else the newest open one. A click focuses a card,
/// which draws a light line to its element, as the element takes the ring;
/// a question's card opens the question in the margin. Docked, the margin
/// stands beside the page while its [PagePane.threads] do (decisions.md, *A
/// note is its thread, beside its element*; L57): Threads brings it with
/// the list over the page, and puts both away, as Escape does; a note or a
/// question picked to show, and a new note, bring it alone. Meanwhile the
/// margin takes its width from the page, never from the chat: the panel
/// keeps its width, the margin slides in from its end, and the page is
/// laid out at what the margin leaves it (L95).
///
/// Beside the margin (L95), the line between the page and the margin
/// takes a drag, which shares the width between them, and a double click,
/// which brings back the margin's width drawn, as the side panel's lines
/// do; the wheel, or a touchpad, over the margin scrolls the page once a
/// card's own scroll can't move; and the page's one scrollbar is the
/// app's, at the margin's end, the page's own hidden.
///
/// On the phone, the threads come up in a sheet over the page's lower half
/// instead, the page in sight above it, where a note's thread opens too, as
/// what's picked for it to show does, its element ringed above the sheet
/// with the light line to it (design page 9 v3, *Phone*; L55).
///
/// With Note on, a click on the page pins a note to what it clicks; with it
/// off, a click works the page, and Ctrl+click still notes, the element
/// under the pointer outlined while Ctrl is held alone: with another key,
/// it is a shortcut, and the outline goes. A new note is a focused card in
/// the margin, level with what it's on, which takes the ring; in the sheet,
/// what it's on is taken above the sheet once the sheet would cover it.
/// Sent, it leaves the page where it was, its card focused in the margin.
/// A new version reloads where you were, at your state and as far down,
/// once a note you're writing is sent or closed, and outlines what changed
/// since the version you saw, until Seen; the first you see outlines
/// nothing, and is seen as it shows.
///
/// On the phone it is the whole screen (design page 9 v3, *Phone*; L56):
/// the phone's app bar, with ←, its title over its version and its chat,
/// and Threads; the page laid out at the screen's own width, as the phone's
/// browser lays it out, the app's zoom aside; and its threads in the sheet,
/// as docked, which the keyboard pushes up. A question picked there opens
/// on its own screen, and one the page opens for takes the page to its
/// element, ringed, with the sheet up on the list. A long press notes, and
/// Back puts the sheet away first. Nothing outlines what changed.
class PagePane extends ConsumerStatefulWidget {
  const PagePane({
    super.key,
    required this.page,
    required this.expanded,
    this.threads = false,
    required this.shows,
    required this.goes,
    this.active = true,
    this.onBack,
    this.spot,
  });

  final PageId page;

  /// Whether Expand gave it the whole window, the page beside its column.
  final bool expanded;

  /// Whether, docked, its threads stand in the margin beside the page
  /// ([SidePanel.pageThreads]).
  final bool threads;

  /// What its column shows.
  final PageShows shows;

  /// How many times you picked where the page goes: each pick takes the
  /// page to what [shows] names again.
  final int goes;

  /// Whether it shows: its tab, in a panel that isn't on its way out. Only
  /// then is what it shows seen, and Ctrl heard.
  final bool active;

  /// Back to the chat's pages, in its bar's first place: the list it was
  /// picked from, or, in a chat's panel, that chat's, however it opened
  /// (L60), or, in a project view's, the list of the chat it belongs to
  /// (L62); null for none, its bar having the page's icon there.
  final VoidCallback? onBack;

  /// Where it opens, as the window Reopen replaced left it (A54): at its
  /// state, as far down, its list over it or not; null to open at what
  /// [shows] names.
  final PageSpot? spot;

  @override
  ConsumerState<PagePane> createState() => _PagePaneState();
}

class _PagePaneState extends ConsumerState<PagePane>
    with TickerProviderStateMixin {
  late final PageSurface _surface;
  late final StreamSubscription<PageEvent> _heard;
  late final PageSpots _spots;

  /// The version the page shows, once loaded, and the one loading.
  int? _shown;
  int? _loading;

  /// Where it opens, as it was handed over ([PagePane.spot]).
  PageSpot? _handed;

  /// Where the page is, as it last told.
  String _address = '';

  /// How far down the page is, as it last told as it scrolled, or as far
  /// as it was last taken.
  double _y = 0;

  /// The [PagePane.goes] it went for last.
  int _wentFor = -1;

  /// The layer it wants on the page, as it last built, and the one it put.
  PageLayer _wanted = const PageLayer();
  PageLayer? _put;
  bool _putting = false;
  bool _syncing = false;

  /// What changed since the version you saw, once compared.
  PageChanges? _changes;

  bool _noting = false;
  bool _ctrl = false;

  /// The colours the page's layer was last given.
  Map<String, String>? _themed;

  /// The version it told the server you saw, and whether it told you saw
  /// a reply.
  int? _sawVersion;
  bool _sawReply = false;

  /// The click a new note is on, kept as its card folds away given the
  /// window, and whether it is being written.
  PageNoteClick? _note;
  bool _composing = false;

  /// Where the clicked element is now, in the page's window, which is
  /// [_viewport] big.
  Rect? _at;
  Size _viewport = Size.zero;
  String? _refusal;
  final _focus = FocusNode();

  /// Where each note's and question's element is, as the page last told,
  /// and which of them show at its state, each one's card in the margin.
  final _places = ValueNotifier<PagePlaces?>(null);
  Set<String> _showingNotes = const {};
  Set<String> _showingQuestions = const {};

  /// Where the margin last laid its cards out, by their keys.
  final _cards = ValueNotifier<Map<String, Rect>>(const {});

  /// How far down the page is and how tall, in its own pixels, as it last
  /// told, for the scrollbar beside its margin (L95).
  final _scroll = ValueNotifier<PageScroll>(const PageScroll());

  /// How far in the margin stands beside the docked page as its threads
  /// come and go (L95): it slides in from the panel's end over the page's
  /// end, which gave it its width.
  late final _marginIn = AnimationController(vsync: this);
  late final _marginInCurved = Motion.curved(_marginIn);
  bool _marginInSet = false;

  /// How wide the margin is, one for every page (L95): as the window keeps
  /// it, set as a drag on the line between it and the page follows the
  /// pointer, and brought to the width kept as that changes, as a double
  /// click on the line brings back the width drawn.
  late final _marginWidth = AnimationController(
    vsync: this,
    value: ref.read(sideWidthsProvider).margin,
    upperBound: double.infinity,
  );

  /// Whether the page shows its own scrollbar, as the app last told it:
  /// not while the app draws one beside the margin (L95).
  bool _ownBarShows = true;

  /// Whether the page's questions and notes show as a list over the page,
  /// beside the margin; on the phone, in the sheet, or a question over the
  /// whole page. Once Threads opens them, or, in the sheet, a note or a
  /// question is picked to show, or as it was handed over.
  late bool _listOpen =
      _handed?.listOpen ?? (_sheeted && widget.shows is! PageList);

  /// Whether the threads come up in the sheet, as on the phone (L55), with
  /// no room for the margin.
  bool get _sheeted =>
      !widget.expanded && FormFactor.of(context) == FormFactor.phone;

  /// Whether the margin stands beside the page: given the window, or
  /// docked while its threads do (L57); never in the sheet.
  bool get _margin => !_sheeted && (widget.expanded || widget.threads);

  /// Whether it is docked beside the chat on a desktop's window, where its
  /// threads take the margin's width from the page.
  bool get _docked => !widget.expanded && !_sheeted;

  /// Whether the margin stands beside the docked page for its threads, or
  /// comes in to, given the window too, so that it stays as the panel
  /// docks again.
  bool get _threadsBeside => !_sheeted && widget.threads;

  @override
  void initState() {
    super.initState();
    // Handed over where it stood, it opens there, not at what it shows.
    _handed = widget.spot;
    if (_handed != null) _wentFor = widget.goes;
    _surface = ref.read(pageWebProvider).surface();
    _heard = _surface.events.listen(_hear);
    _spots = ref.read(pageSpotsProvider)
      ..tell(widget.page, _spotNow, here: _spotHere);
    HardwareKeyboard.instance.addHandler(_key);
    ref.listenManual(pageViewProvider(widget.page), (last, next) {
      if (next.value case final view?) {
        _loadIfNew(view);
        _forgetDeleted(last?.value, view);
      }
    }, fireImmediately: true);
    // As the side panel's widths move (side_panel.dart's `_useWidth`).
    ref.listenManual(sideWidthsProvider.select((widths) => widths.margin), (
      _,
      margin,
    ) {
      if (_marginWidth.value == margin) return;
      unawaited(
        _marginWidth.animateTo(
          margin,
          duration: Motion.of(context).long,
          curve: Motion.curve,
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The layer follows the app's theme, as it changes.
    if (_shown != null) unawaited(_theme());
    _marginIn.duration = Motion.of(context).medium;
    // It stands as it opens, and moves as it changes after.
    if (!_marginInSet) {
      _marginInSet = true;
      _marginIn.value = _threadsBeside ? 1 : 0;
    } else {
      _moveMargin();
    }
  }

  /// Brings the margin in beside the docked page as its threads come, or
  /// takes it out as they go.
  void _moveMargin() {
    if (_threadsBeside) {
      if (_marginIn.status != AnimationStatus.forward &&
          !_marginIn.isCompleted) {
        unawaited(_marginIn.forward());
      }
    } else if (_marginIn.status != AnimationStatus.reverse &&
        !_marginIn.isDismissed) {
      unawaited(_marginIn.reverse());
    }
  }

  /// Gives the page's layer the app's colours, once they changed.
  Future<void> _theme() async {
    final colors = _colorsOf(Palette.of(context));
    if (mapEquals(colors, _themed)) return;
    _themed = colors;
    await _quietly(
      _surface.theme(colors),
      "while giving a page the app's colours",
    );
  }

  @override
  void didUpdateWidget(PagePane oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ctrl let go while the page hid stays let go.
    if (oldWidget.active && !widget.active && _ctrl) {
      _ctrl = false;
      unawaited(_quietly(_surface.ctrl(false), 'while letting Ctrl go'));
    }
    // What's picked for it to show opens in the sheet, or a question over
    // the page; beside the page, the margin shows it, and the list gives way
    // to it, as it does to the threads put away.
    if (widget.goes != oldWidget.goes) {
      _listOpen = _sheeted && widget.shows is! PageList;
    } else if ((widget.expanded && !oldWidget.expanded) ||
        (oldWidget.threads && !_margin)) {
      _listOpen = false;
    }
    _moveMargin();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _spots.forget(widget.page, _spotNow);
    unawaited(_heard.cancel());
    _surface.dispose();
    _focus.dispose();
    _places.dispose();
    _cards.dispose();
    _scroll.dispose();
    _marginInCurved.dispose();
    _marginIn.dispose();
    _marginWidth.dispose();
    super.dispose();
  }

  /// Lets the note it shows go once you deleted it (S81), as [view], after
  /// [last], no longer holds it: in the margin none is focused, and in the
  /// sheet the list shows in its thread's place.
  void _forgetDeleted(AgentPageView? last, AgentPageView view) {
    if (widget.shows case PageNoteShows(:final note)
        when (last?.notes.any((each) => each.id == note) ?? false) &&
            !view.notes.any((each) => each.id == note)) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }

  /// Loads [view] once it is a version the page doesn't show yet, but while
  /// you write a note, which it waits for.
  void _loadIfNew(AgentPageView view) {
    if (view.version == _shown || view.version == _loading) return;
    if (_composing && _shown != null) return;
    unawaited(_load(view));
  }

  Future<void> _load(AgentPageView view) async {
    final first = _shown == null;
    _loading = view.version;
    try {
      final web = ref.read(pageWebProvider);
      // The first opens where the panel was opened for, or where it was
      // handed over; a new version where you were, as far down.
      final address = first
          ? _handed?.address ?? _addressFor(widget.shows, view)
          : _address;
      final y = first ? _handed?.y : await _surface.scrollY();
      final url = await web.urlOf(
        widget.page,
        view.version,
        view.file,
        address: address,
      );
      await _surface.load(url);
      if (!mounted) return;
      _address = address;
      // A page loaded anew shows its own scrollbar, until the margin's
      // hides it again.
      _ownBarShows = true;
      // A page loaded anew takes the app's colours as they are now.
      _themed = null;
      await _theme();
      if (!mounted) return;
      await _surface.noting(_noting);
      if (y != null) {
        await _surface.scrollTo(y);
        _y = y;
      }
      if (!mounted) return;
      setState(() {
        _shown = view.version;
        _put = null;
      });
    } catch (error, stack) {
      _report(error, stack, 'while loading a page');
    } finally {
      if (_loading == view.version) _loading = null;
    }
    // One that came meanwhile loads next.
    if (!mounted) return;
    if (ref.read(pageViewProvider(widget.page)).value case final latest?) {
      _loadIfNew(latest);
    }
  }

  /// Where the page stands now, for Reopen to hand over: its state, as far
  /// down, and its list over it or not; until it loads, where it was handed
  /// over, or nothing.
  Future<PageSpot?> _spotNow() async {
    if (_shown == null) return _handed;
    return PageSpot(
      address: _address,
      y: await _surface.scrollY(),
      listOpen: _listOpen,
    );
  }

  /// Where the page stands as the pane last heard it, at once, for the
  /// panel the chat area leaves to keep (A60): as [_spotNow], as far down
  /// as the page last told as it scrolled.
  PageSpot? _spotHere() {
    if (_shown == null) return _handed;
    return PageSpot(address: _address, y: _y, listOpen: _listOpen);
  }

  /// Where the page opens for [shows]: a note's state or a question's, else
  /// its own start.
  String _addressFor(PageShows shows, AgentPageView view) => switch (shows) {
    PageNoteShows(:final note) =>
      view.notes.where((each) => each.id == note).firstOrNull?.address ?? '',
    PageQuestionShows(:final question) => _decision(question)?.pageAt ?? '',
    PageList() => '',
  };

  Decision? _decision(DecisionId id) => ref
      .read(decisionsProvider)
      .value
      ?.where((each) => each.id == id)
      .firstOrNull;

  /// Whether it is the phone's whole screen.
  bool get _phone => FormFactor.of(context) == FormFactor.phone;

  /// The layer's colours, the app's own in its theme, as CSS: a
  /// translucent one, as the lines are, keeps its alpha.
  static Map<String, String> _colorsOf(Palette palette) {
    String css(Color color) {
      final argb = color.toARGB32();
      final alpha = argb >>> 24;
      if (alpha == 0xFF) {
        return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      }
      final rgb = [(argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF];
      return 'rgba(${rgb.join(', ')}, ${(alpha / 255).toStringAsFixed(2)})';
    }

    return {
      'accent': css(palette.accent),
      'ink': css(palette.ink),
      'ink2': css(palette.ink2),
      'ink3': css(palette.ink3),
      'surface': css(palette.surface),
      'line2': css(palette.line2),
    };
  }

  void _hear(PageEvent event) {
    if (!mounted) return;
    final reading = ref.read(pageReadingProvider(widget.page).notifier);
    switch (event) {
      case PageReady(:final address, :final name) ||
          PageAt(:final address, :final name):
        _address = address;
        reading.named({address: name});
      case PageNoteClick():
        _compose(event);
      case PageRect(:final rect, :final viewport):
        setState(() {
          if (rect != null) _at = rect;
          _viewport = viewport;
        });
      case PageFound(:final found):
        _placed(found);
      case PagePlaces(:final notes, :final questions, :final y, :final height):
        _y = y;
        _scroll.value = PageScroll(
          y: y,
          height: height,
          viewport: event.viewport,
        );
        // As far down alone, the page scrolling with nothing on it to
        // follow, moves nothing of the app's.
        final last = _places.value;
        if (last != null &&
            mapEquals(last.notes, notes) &&
            mapEquals(last.questions, questions) &&
            last.viewport == event.viewport) {
          return;
        }
        _places.value = event;
        Set<String> showing(Map<String, Rect?> places) => {
          for (final MapEntry(:key, :value) in places.entries)
            if (value != null) key,
        };
        final showingNotes = showing(notes);
        final showingQuestions = showing(questions);
        // The cards follow the page in layout alone, but for one that
        // comes or goes.
        if (!setEquals(showingNotes, _showingNotes) ||
            !setEquals(showingQuestions, _showingQuestions)) {
          setState(() {
            _showingNotes = showingNotes;
            _showingQuestions = showingQuestions;
          });
        }
    }
  }

  /// Keeps where the layer found each note and question, as the list and
  /// the questions' order read them, and what each question's element is
  /// called.
  void _placed(LayerFound found) {
    DecisionId? idOf(String key) => switch (int.tryParse(key)) {
      final id? => DecisionId(id),
      null => null,
    };
    ref
        .read(pageReadingProvider(widget.page).notifier)
        .placed(
          notes: found.notes,
          questions: {
            for (final MapEntry(:key, :value) in found.questions.entries)
              ?idOf(key): value,
          },
          questionsOn: {
            for (final MapEntry(:key, :value) in found.questionsOn.entries)
              ?idOf(key): value,
          },
        );
  }

  /// Tells the page Ctrl is held alone, or not, while it shows: the page
  /// itself may not hear it, under the window's keys. Another key with it
  /// makes it a shortcut's, which notes nothing. Escape puts the threads
  /// away: docked, the margin and the list, on the phone the sheet, and the
  /// list over the page given the window,
  /// or else lets the focused card go, wherever the focus is, while no note
  /// is being written.
  bool _key(KeyEvent event) {
    if (!mounted) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyDownEvent || !widget.active || _composing) return false;
      if (_docked && (widget.threads || _listOpen)) {
        _putThreadsAway();
        return true;
      }
      if (_listOpen) {
        _putListAway();
        return true;
      }
      return _unfocus();
    }
    final ctrl =
        event.logicalKey == LogicalKeyboardKey.controlLeft ||
        event.logicalKey == LogicalKeyboardKey.controlRight ||
        event.logicalKey == LogicalKeyboardKey.control;
    final bool held;
    if (ctrl) {
      if (event is KeyRepeatEvent) return false;
      held = widget.active && HardwareKeyboard.instance.isControlPressed;
    } else if (event is KeyDownEvent) {
      // A shortcut's.
      held = false;
    } else {
      return false;
    }
    if (held != _ctrl) {
      _ctrl = held;
      unawaited(_quietly(_surface.ctrl(held), 'while telling the page Ctrl'));
    }
    return false;
  }

  /// Lets the focused card go, in the margin: none is focused, and the
  /// newest open note shows whole again. Whether one was.
  bool _unfocus() {
    if (!_margin || widget.shows is! PageNoteShows) return false;
    ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    return true;
  }

  /// A click on the page lets the focused card go.
  void _pageDown(PointerDownEvent _) {
    if (!_composing) _unfocus();
  }

  /// Threads: docked, stands the threads in the margin with their list over
  /// the page, widening the panel, or puts them away (L57); otherwise brings
  /// the list, or the sheet, or puts it away.
  void _toggleList() {
    if (_docked) {
      if (widget.threads || _listOpen) return _putThreadsAway();
      setState(() => _listOpen = true);
      ref.read(sidePanelProvider.notifier).openPageThreads();
    } else if (_listOpen) {
      _putListAway();
    } else {
      setState(() => _listOpen = true);
    }
  }

  /// Docked, puts the threads away with their list, giving the panel's
  /// width back: nothing stays focused, and the ring goes.
  void _putThreadsAway() {
    setState(() => _listOpen = false);
    ref.read(sidePanelProvider.notifier).closePageThreads();
  }

  /// Puts the sheet, or the list over the page, away. In the sheet, what it
  /// showed goes with it: nothing stays focused, and the ring goes.
  void _putListAway() {
    setState(() => _listOpen = false);
    if (_sheeted && widget.shows is! PageList) {
      ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }

  /// Puts the phone's sheet away whatever it holds, as a swipe down of it or
  /// a tap on the page above it does (L97): a note being written in it, its
  /// thread or the list.
  void _putSheetAway() {
    _closeComposer();
    _putListAway();
  }

  void _toggleNoting() {
    setState(() => _noting = !_noting);
    if (_shown != null) {
      unawaited(_quietly(_surface.noting(_noting), 'while turning Note'));
    }
  }

  // ---- The page as the app has it: its layer, where it goes, what's seen.

  void _scheduleSync() {
    if (_syncing) return;
    _syncing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncing = false;
      unawaited(_sync());
    });
  }

  Future<void> _sync() async {
    if (!mounted || _shown == null || _putting) return;
    // One scrollbar beside the margin, the app's at its end (L95).
    final ownBar = !_margin;
    if (ownBar != _ownBarShows) {
      _ownBarShows = ownBar;
      await _quietly(
        _surface.ownBar(ownBar),
        "while showing or hiding a page's scrollbar",
      );
      if (!mounted) return;
    }
    final wanted = _wanted;
    if (wanted != _put) {
      _putting = true;
      _put = wanted;
      try {
        final found = await _surface.layer(wanted);
        if (!mounted) return;
        _placed(found);
        await _readNames();
      } catch (error, stack) {
        _report(error, stack, "while putting the app's layer on a page");
      } finally {
        _putting = false;
      }
      if (!mounted) return;
      // What came meanwhile goes on now; where to go waits for the ring.
      return _sync();
    }
    if (widget.goes != _wentFor) {
      _wentFor = widget.goes;
      await _quietly(_go(widget.shows), 'while taking a page to an element');
    }
    _see();
  }

  /// Reads the names of the states the page's notes and questions stand
  /// at, and where it is.
  Future<void> _readNames() async {
    final view = ref.read(pageViewProvider(widget.page)).value;
    final addresses = {
      _address,
      for (final note in view?.notes ?? const <PageNote>[]) note.address,
      for (final question in ref.read(pageQuestionsProvider(widget.page)))
        question.pageAt ?? '',
    }..remove('');
    if (addresses.isEmpty) return;
    final names = await _surface.names(addresses.toList());
    if (!mounted) return;
    ref.read(pageReadingProvider(widget.page).notifier).named(names);
  }

  /// Takes the page to what [shows] names: its state, then its element in
  /// the window's middle, or, docked, a note's in the middle of the room
  /// above the sheet its thread comes up in, and on the phone a question's
  /// too, above the sheet its list comes up in.
  Future<void> _go(PageShows shows) async {
    // The page's own start, from another state.
    String? to(String address) =>
        address.isNotEmpty ? address : (_address.isEmpty ? null : '#');
    switch (shows) {
      case PageNoteShows(:final note):
        final view = ref.read(pageViewProvider(widget.page)).value;
        final found = view?.notes.where((each) => each.id == note).firstOrNull;
        if (found == null) return;
        await _surface.go(
          to(found.address),
          path: found.path,
          text: found.text,
          covered: _sheeted ? _sheetShare : 0,
        );
      case PageQuestionShows(:final question):
        final decision = _decision(question);
        if (decision == null) return;
        // On the phone, the sheet comes up on the list under it.
        await _surface.go(
          to(decision.pageAt ?? ''),
          path: decision.pageOn,
          covered: _phone ? _sheetShare : 0,
        );
      case PageList():
        return;
    }
  }

  /// Tells the server you saw what the page shows: the first version you
  /// see as it shows, one that changed nothing you can see as well, and a
  /// reply.
  void _see() {
    final page = ref.read(agentPageProvider(widget.page));
    final shown = _shown;
    if (!widget.active || page == null || shown == null) return;
    final unseen = page.seenVersion < shown;
    final alike = _changes != null && _changes!.count == 0;
    if (unseen && (page.seenVersion == 0 || alike) && _sawVersion != shown) {
      _sawVersion = shown;
      unawaited(_seeIn(version: shown));
    }
    if (!page.replyUnseen) {
      _sawReply = false;
    } else if (!_sawReply) {
      _sawReply = true;
      unawaited(_seeIn());
    }
  }

  Future<void> _seeIn({int? version}) => _quietly(
    ref.read(backendProvider).seeAgentPage(widget.page, version: version),
    'while marking a page seen',
  );

  // ---- The composer.

  void _compose(PageNoteClick click) {
    setState(() {
      _note = click;
      _composing = true;
      _at = click.rect;
      _viewport = click.viewport;
      _refusal = null;
    });
    unawaited(
      _quietly(
        _surface.anchor(click.path, text: click.text),
        'while following a note',
      ),
    );
    // Docked, the threads stand beside the page for it (L57).
    if (_docked) ref.read(sidePanelProvider.notifier).openPageThreads();
    // In the sheet, an element it would cover is taken above it first, as a
    // picked thread's is, so you see what you note as you write (L55).
    if (_sheeted &&
        click.rect.bottom > click.viewport.height * (1 - _sheetShare)) {
      unawaited(
        _quietly(
          _surface.go(
            null,
            path: click.path,
            text: click.text,
            covered: _sheetShare,
          ),
          'while taking a page to a note',
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _composing) _focus.requestFocus();
    });
  }

  void _closeComposer() {
    if (!_composing) return;
    setState(() {
      _composing = false;
      _refusal = null;
      // The sheet keeps the note as it goes; in the margin, its card folds
      // away first.
      if (_sheeted) _note = null;
    });
    unawaited(_quietly(_surface.anchor(null), 'while following a note'));
    if (ref.read(pageViewProvider(widget.page)).value case final latest?) {
      _loadIfNew(latest);
    }
  }

  /// The open question [click] notes on, its element holding the one
  /// clicked.
  Decision? _questionOf(PageNoteClick click) => switch (click.question) {
    final id? => switch (int.tryParse(id)) {
      final id? => _decision(DecisionId(id)),
      null => null,
    },
    null => null,
  };

  /// Whether a new note can go: written while its card is open on a click
  /// at a state the page shows.
  bool _canSend() => _composing && _note != null && _shown != null;

  /// Sends [words], the new note's, which the box took out as it sent,
  /// and puts it back if this throws, saying why ([_notSent]).
  Future<void> _send(String words) async {
    final click = _note;
    final shown = _shown;
    if (!_composing || click == null || shown == null) return;
    setState(() => _refusal = null);
    final backend = ref.read(backendProvider);
    // A note on a question's element goes to that question (pages.md,
    // *S52's rule review*), with the element you clicked in it, as a
    // page's note keeps its own (A53).
    if (_questionOf(click) case final question?) {
      await backend.noteDecision(
        question.id,
        version: question.latestVersion,
        pin: 'q',
        text: words.trim(),
        path: click.path,
        element: click.text,
        address: click.address,
        pageVersion: shown,
      );
      if (!mounted) return;
      _sent(PageQuestionShows(question.id));
    } else {
      final entry = await backend.noteOnPage(
        widget.page,
        version: shown,
        path: click.path,
        text: click.text,
        address: click.address,
        words: words.trim(),
      );
      if (!mounted) return;
      _sent(switch (entry.note) {
        final note? => PageNoteShows(note),
        null => null,
      });
    }
  }

  void _notSent(String reason) {
    if (mounted) setState(() => _refusal = reason);
  }

  /// Closes the composer on the note just sent, which went to [to], and
  /// leaves the page where it was (decisions.md, *A note is its thread*;
  /// L55, L57): what it went to is focused in the margin, where its card
  /// stays; in the sheet, the sheet goes with it, and nothing stays
  /// focused.
  void _sent(PageShows? to) {
    _closeComposer();
    if (_sheeted) {
      _putListAway();
    } else if (to != null) {
      ref.read(sidePanelProvider.notifier).focusOnPage(to);
    }
  }

  // ----

  Future<void> _quietly(Future<void> future, String doing) async {
    try {
      await future;
    } catch (error, stack) {
      _report(error, stack, doing);
    }
  }

  void _report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    final view = ref.watch(pageViewProvider(widget.page)).value;
    final questions = ref.watch(pageQuestionsProvider(widget.page));
    final reading = ref.watch(pageReadingProvider(widget.page));
    final shown = _shown;
    final seen = page?.seenVersion ?? 0;
    final phone = _phone;
    // The phone outlines nothing that changed, and has no Seen.
    final changes = !phone && shown != null && seen > 0 && seen < shown
        ? ref.watch(pageChangesProvider((widget.page, seen, shown))).value
        : null;
    _changes = changes;
    final notes = view?.notes ?? const <PageNote>[];
    final expanded = widget.expanded;
    final margin = _margin;
    final click = _note;
    _wanted = PageLayer(
      notes: [
        for (final note in notes)
          LayerNote(id: note.id, path: note.path, text: note.text),
      ],
      questions: [
        for (final question in questions)
          if (question.pageOn != null)
            LayerQuestion(id: '${question.id.value}', on: question.pageOn),
      ],
      changes: changes?.outline ?? const [],
      // The element a new note is on takes the ring, as its card is focused
      // in the margin, or, on the phone, as it comes up in the sheet.
      ring: switch (widget.shows) {
        _ when _composing && click != null => (
          path: click.path,
          text: click.text,
        ),
        PageNoteShows(:final note) => switch (notes
            .where((each) => each.id == note)
            .firstOrNull) {
          final note? => (path: note.path, text: note.text),
          null => null,
        },
        PageQuestionShows(:final question) => switch (_decision(
          question,
        )?.pageOn) {
          final on? => (path: on, text: ''),
          null => null,
        },
        PageList() => null,
      },
    );
    _scheduleSync();

    final motion = Motion.of(context);
    void showVersion() =>
        unawaited(_quietly(_surface.firstChange(), 'while showing a change'));
    final threads = questions.length + notes.where((note) => note.open).length;
    // Its title goes back to the message that brought it, its newest card
    // in the chat it belongs to (navigation.md, *A thing's head carries its
    // links*).
    final shows = DecisionShows.of(context, ref);
    final VoidCallback? toItsCard = switch (page) {
      final page? => () => landOnCard(
        context,
        ref,
        page.chat,
        page: page.id,
        shows: shows,
      ),
      null => null,
    };
    final pane = ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (phone)
            _PhoneBar(
              page: page,
              shown: shown,
              threads: threads,
              listOpen: _listOpen,
              onList: _toggleList,
              onTitle: toItsCard,
            )
          else
            _PageBar(
              page: page,
              shown: shown,
              expanded: expanded,
              changes: changes?.count ?? 0,
              canSee: shown != null && seen > 0 && seen < shown,
              noting: _noting,
              threads: threads,
              // Docked, it is on while the threads stand beside the page.
              listOpen: _docked ? widget.threads || _listOpen : _listOpen,
              onSeen: shown == null
                  ? null
                  : () => unawaited(_seeIn(version: shown)),
              onNoting: _toggleNoting,
              onList: _toggleList,
              onBack: widget.onBack,
              onTitle: toItsCard,
              toSend: ref.watch(pageNotesToSendProvider(widget.page)),
            ),
          Expanded(
            child: ListenableBuilder(
              // As the margin slides in and out, and as its line moves.
              listenable: Listenable.merge([_marginIn, _marginWidth]),
              builder: (context, _) => LayoutBuilder(
                builder: (context, room) {
                  // The page is laid out at the width it has once the panel
                  // rests, docked or given the window, from the start of the
                  // panel's motion, and shows as much of it as the room lets:
                  // it lays out once as the panel moves, not at each of its
                  // widths, and the motion uncovers it (L45). Docked, that is
                  // the panel's own width, as a drag on its line leaves it
                  // (L46). Beside the margin, the page takes the rest of it,
                  // the margin as wide as its line leaves it, down to the
                  // page's least, and the margin's own least in a panel too
                  // narrow for both (L95).
                  final widths = PanelWidths.of(context);
                  final whole = widths?.whole ?? room.maxWidth;
                  final docked = widths?.docked ?? room.maxWidth;
                  final rest = expanded ? whole : docked;
                  // What the pane has at rest, docked beside the panel's
                  // edge.
                  final held = expanded || widths == null
                      ? rest
                      : rest - SidePanelView.edgeWidth;
                  // The page is laid out beside the margin as it stands at
                  // rest; the margin itself, at each frame, as wide as its
                  // own or as leaves the page its least in the room it has
                  // now, so that it narrows with the panel as collapsing
                  // returns it and widens as Expand grows it (motion.md,
                  // *Side panel*).
                  final marginAtRest = SideWidths.marginWithin(
                    _marginWidth.value,
                    room: held,
                  );
                  final marginWidth = SideWidths.marginWithin(
                    _marginWidth.value,
                    room: room.maxWidth,
                  );
                  // Docked, the margin slides in from the panel's end as its
                  // threads come, and out as they go; given the window, it
                  // comes in from there as the panel grows, and goes as the
                  // panel docks again without them.
                  final threadsIn = _sheeted ? 0.0 : _marginInCurved.value;
                  final growsIn = !expanded
                      ? 0.0
                      : whole - docked > 1
                      ? clampDouble(
                          (room.maxWidth - docked) / (whole - docked),
                          0,
                          1,
                        )
                      : 1.0;
                  final grown = math.max(threadsIn, growsIn);
                  // The page keeps the width it gave the margin until the
                  // margin is out.
                  final besideMargin =
                      expanded || (!_sheeted && (margin || threadsIn > 0));
                  final pageWidth = besideMargin ? held - marginAtRest : rest;
                  final marginLeft = room.maxWidth - marginWidth * grown;
                  // The line between them, once the margin stands whole, on
                  // a desktop's window, as the side panel's lines are.
                  final marginLine =
                      margin &&
                      grown == 1 &&
                      (room.maxWidth - held).abs() < .5 &&
                      ref.watch(windowFrameProvider) != null;
                  // The page's own pixels to the window's.
                  final scale = _viewport.width > 0
                      ? pageWidth / _viewport.width
                      : 1.0;
                  final at = _at;
                  final element = click == null || at == null
                      ? null
                      : Rect.fromLTWH(
                          at.left * scale,
                          at.top * scale,
                          at.width * scale,
                          at.height * scale,
                        );
                  final surface = _surface.build(context);
                  final pageView = ColoredBox(
                    color: palette.well,
                    child: Listener(
                      onPointerDown: _pageDown,
                      // On the phone, the page is laid out at the screen's own
                      // width and drawn at its own pixels, as the phone's
                      // browser does, under none of the app's zoom.
                      child: phone
                          ? Zoom(
                              factor: 1 / Zoom.factorOf(context),
                              child: surface,
                            )
                          : surface,
                    ),
                  );
                  // In the sheet, what it holds: a new note, as it's written,
                  // else the list or a note's thread from Threads, and the
                  // list under a question picked to show.
                  final list = _PageList(
                    key: const ValueKey(PageList()),
                    page: widget.page,
                    inSheet: true,
                  );
                  final Widget? sheet = !_sheeted
                      ? null
                      : switch (widget.shows) {
                          _ when _composing && click != null => _NewNoteCard(
                            key: const ValueKey('note'),
                            click: click,
                            name: click.name ?? reading.nameOf(click.address),
                            onQuestion: _questionOf(click),
                            page: widget.page,
                            focus: _focus,
                            refusal: _refusal,
                            ready: _canSend,
                            onSend: _send,
                            onNotSent: _notSent,
                            onClose: _closeComposer,
                            boxed: false,
                          ),
                          _ when !_listOpen => null,
                          PageList() => list,
                          PageNoteShows(:final note) => _SheetThread(
                            key: ValueKey(widget.shows),
                            page: widget.page,
                            note: note,
                            active: widget.active,
                            onShowVersion: showVersion,
                          ),
                          PageQuestionShows() => list,
                        };
                  // In the sheet, the thread it holds draws its line.
                  final sheetThread = switch (widget.shows) {
                    PageNoteShows(:final note)
                        when _sheeted && _listOpen && !_composing =>
                      '$_noteKey$note',
                    _ => null,
                  };
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: math.max(0, marginLeft),
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topLeft,
                            minWidth: pageWidth,
                            maxWidth: pageWidth,
                            child: pageView,
                          ),
                        ),
                      ),
                      // On the phone, the sheet over the page's lower half
                      // (design page 9, *Its threads* and *A thread*; L55).
                      Positioned.fill(
                        child: _PageSheet(
                          onClose: _putSheetAway,
                          line: (sheetAt, moving) => PageThreadLine(
                            card: sheetThread,
                            cards: _cards,
                            places: _places,
                            element: null,
                            pageWidth: pageWidth,
                            marginLeft: marginLeft,
                            sheet: sheetAt,
                            moving: moving,
                          ),
                          child: sheet,
                        ),
                      ),
                      if (besideMargin)
                        Positioned(
                          left: marginLeft,
                          top: 0,
                          bottom: 0,
                          width: marginWidth,
                          child: _PageScroll(
                            scroll: _scroll,
                            pageWidth: pageWidth,
                            onScrollTo: (y) => unawaited(
                              _quietly(
                                _surface.scrollTo(y),
                                'while scrolling a page from its scrollbar',
                              ),
                            ),
                            onScrollDown: (by, {required glides}) => unawaited(
                              _quietly(
                                _surface.scrollDown(by, glides: glides),
                                'while scrolling a page from its margin',
                              ),
                            ),
                            child: _Margin(
                              page: widget.page,
                              shows: widget.shows,
                              active: widget.active,
                              places: _places,
                              showingNotes: _showingNotes,
                              showingQuestions: _showingQuestions,
                              pageWidth: pageWidth,
                              laidWidth: marginAtRest,
                              cards: _cards,
                              onShowVersion: showVersion,
                              composer: click == null || element == null
                                  ? null
                                  : (
                                      top: element.top,
                                      child: _Grow(
                                        open: _composing,
                                        onGone: _composerGone,
                                        child: _NewNoteCard(
                                          click: click,
                                          name:
                                              click.name ??
                                              reading.nameOf(click.address),
                                          onQuestion: _questionOf(click),
                                          page: widget.page,
                                          focus: _focus,
                                          refusal: _refusal,
                                          ready: _canSend,
                                          onSend: _send,
                                          onNotSent: _notSent,
                                          onClose: _closeComposer,
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      if (besideMargin)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: PageThreadLine(
                              card: _focusedCard(element),
                              cards: _cards,
                              places: _places,
                              element: element,
                              pageWidth: pageWidth,
                              marginLeft: marginLeft,
                            ),
                          ),
                        ),
                      // Beside the margin, the list over the page, from Threads
                      // at the bar's end, what's picked from it showing in
                      // the margin; in the sheet, a question over the whole page.
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: math.max(0, marginLeft),
                        child: AnimatedSwitcher(
                          duration: motion.medium,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.reverseCurve,
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, shows) => FadeTransition(
                            opacity: shows,
                            child: ScaleTransition(
                              scale: Tween(begin: .96, end: 1.0).animate(shows),
                              alignment: Alignment.topRight,
                              child: child,
                            ),
                          ),
                          child: switch (widget.shows) {
                            _ when !_listOpen => const SizedBox.shrink(),
                            _ when margin => _ListOver(
                              key: const ValueKey('list'),
                              child: _PageList(page: widget.page),
                            ),
                            PageQuestionShows(:final question) when !phone =>
                              _ListOver(
                                key: ValueKey(widget.shows),
                                child: _PageQuestion(
                                  page: widget.page,
                                  id: question,
                                  active: widget.active,
                                ),
                              ),
                            _ => const SizedBox.shrink(),
                          },
                        ),
                      ),
                      // The line between the page and its margin (L95), over
                      // the list beside it.
                      if (marginLine)
                        Positioned(
                          left: marginLeft - SideLine.reach,
                          top: 0,
                          bottom: 0,
                          width: 2 * SideLine.reach,
                          child: SideLine(
                            width: _marginWidth,
                            widensLeft: true,
                            within: (width) =>
                                SideWidths.marginWithin(width, room: held),
                            onLeft: ref
                                .read(sideWidthsProvider.notifier)
                                .leaveMargin,
                            onDrawn: () => ref
                                .read(sideWidthsProvider.notifier)
                                .leaveMargin(SideWidths.drawnMargin),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
    if (!phone) return pane;
    // On the phone, Back puts the sheet away first, a note's with it, as it
    // closes what's over a screen, and the next Back leaves the page.
    return PopScope(
      canPop: !_listOpen && !_composing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_composing) {
          _closeComposer();
        } else {
          _putListAway();
        }
      },
      child: pane,
    );
  }

  void _composerGone() {
    if (mounted && !_composing) setState(() => _note = null);
  }

  /// The card the light line goes from, given the window: the composer's
  /// while you write a note, else the focused note's while its element
  /// shows.
  String? _focusedCard(Rect? element) {
    if (_composing) return element == null ? null : _composerKey;
    return switch (widget.shows) {
      PageNoteShows(:final note) when _showingNotes.contains(note) =>
        '$_noteKey$note',
      _ => null,
    };
  }
}

/// The margin's keys for a note's card, as `n:n3`, a question's, as `q:9`,
/// and the composer's.
const _noteKey = 'n:';
const _questionKey = 'q:';
const _composerKey = 'composer';

/// The page's bar (design page 9's `.pbar`): its topic, given the window
/// its file, and the version it shows, cut at its end in a narrow panel;
/// once a version came since the one you saw, how many changes it outlines
/// and Seen; then Threads, which counts the page's open questions and
/// threads and brings them up, in the sheet on the phone and as a list over the
/// page given the window, and puts them away, its icon alone docked
/// (`#d-docked`), and Note, which turns note mode on and off. Before
/// Threads, the notes' switch, and on Together Send notes with how many
/// wait while any does, its words given the window (S81).
class _PageBar extends StatelessWidget {
  const _PageBar({
    required this.page,
    required this.shown,
    required this.expanded,
    required this.changes,
    required this.canSee,
    required this.noting,
    required this.threads,
    required this.listOpen,
    required this.onSeen,
    required this.onNoting,
    required this.onList,
    required this.onBack,
    required this.onTitle,
    required this.toSend,
  });

  final AgentPage? page;

  /// What its title does: go back to the message that brought the page.
  final VoidCallback? onTitle;
  final int? shown;

  /// How many of your notes on the page wait to be sent (S81).
  final int toSend;

  /// Whether the page has the window, its file named in its bar.
  final bool expanded;

  final int changes;
  final bool canSee;
  final bool noting;

  /// How many of the page's questions and threads are open.
  final int threads;

  /// Whether the sheet, or the list over the page, shows.
  final bool listOpen;

  final VoidCallback? onSeen;
  final VoidCallback onNoting;
  final VoidCallback onList;

  /// Back to the chat's pages; null for none.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final page = this.page;
    final shown = this.shown;
    final onBack = this.onBack;
    return PanelBar(
      height: 44,
      child: Container(
        // The back arrow's icon stands about where the page's would.
        padding: EdgeInsets.fromLTRB(
          onBack != null
              ? 6
              : expanded
              ? 18
              : 14,
          0,
          12,
          0,
        ),
        decoration: BoxDecoration(
          color: palette.page,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          child: CustomMultiChildLayout(
            delegate: _BarLayout(gap: expanded ? 10 : 8),
            children: [
              // What the page is takes the room the rest leaves, its file
              // cut short first, then its end.
              LayoutId(
                id: _BarPart.title,
                child: CutRow(
                  spacing: expanded ? 10 : 8,
                  children: [
                    if (onBack != null)
                      BackButtonGhost(
                        label: "The chat's pages",
                        onPressed: onBack,
                      )
                    else
                      Glyph(Glyphs.web, size: 14, color: palette.ink3),
                    if (page != null) ...[
                      _TitleLink(
                        onPressed: onTitle,
                        child: Text(
                          page.topicLabel,
                          style: TextStyle(
                            fontSize: FontSizes.m,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      if (expanded)
                        Flexible(
                          child: Text(
                            page.file,
                            style: const TextStyle(
                              fontFamily: Fonts.mono,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                    ],
                    if (shown != null) Text('v$shown'),
                  ],
                ),
              ),
              if (canSee && changes > 0)
                LayoutId(
                  id: _BarPart.changes,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      WholePixelBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.accent,
                        ),
                        child: const SizedBox.square(dimension: 7),
                      ),
                      Flexible(
                        child: Text(
                          '$changes ${changes == 1 ? 'change' : 'changes'} '
                          'since you looked',
                          style: TextStyle(color: palette.ink2),
                        ),
                      ),
                    ],
                  ),
                ),
              LayoutId(
                id: _BarPart.buttons,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (canSee)
                      Button(label: 'Seen', small: true, onPressed: onSeen),
                    // The notes' switch, and Send notes after it while notes
                    // wait (S81).
                    if (page != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _NotesSwitch(page: page),
                          _SendNotes(
                            page: page,
                            count: toSend,
                            shows: expanded,
                            gap: 8,
                          ),
                        ],
                      ),
                    _BarButton(
                      glyph: Glyphs.thread,
                      label: 'Threads',
                      // Docked, its icon and its count alone.
                      shows: expanded,
                      count: threads,
                      on: listOpen,
                      ghost: true,
                      onPressed: onList,
                    ),
                    _BarButton(
                      glyph: Glyphs.notePlus,
                      label: 'Note',
                      on: noting,
                      onPressed: onNoting,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page's title in its bar, [child], a link back to the message that
/// brought the page once [onPressed] is given (navigation.md, *A thing's
/// head carries its links*), as a decision's head links back to its card.
class _TitleLink extends StatelessWidget {
  const _TitleLink({required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (onPressed) {
    final onPressed? => HeadLink(
      label: 'The message that brought it',
      onPressed: onPressed,
      child: child,
    ),
    null => child,
  };
}

/// The page's bar on the phone (design page 9 v3, *Phone*): the phone's app
/// bar, with ←, which goes Back; the page's title over the version it shows
/// and its chat, muted; and Threads, its icon and its count, as docked,
/// which brings the page's questions and threads up in the sheet and puts
/// them away.
class _PhoneBar extends ConsumerWidget {
  const _PhoneBar({
    required this.page,
    required this.shown,
    required this.threads,
    required this.listOpen,
    required this.onList,
    required this.onTitle,
  });

  final AgentPage? page;
  final int? shown;
  final int threads;
  final bool listOpen;
  final VoidCallback onList;

  /// What its title does: go back to the chat, at the message that brought
  /// the page.
  final VoidCallback? onTitle;

  /// The type size of the title (`.ab-t b`).
  static const _titleSize = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final page = this.page;
    final chat = page?.chat;
    final chatName = chat == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull
                  ?.name,
            ),
          );
    final under = [if (shown != null) 'v$shown', ?chatName].join(' · ');
    return PhoneAppBar(
      onBack: () => Navigator.of(context).maybePop(),
      title: DefaultTextStyle.merge(
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TitleLink(
              onPressed: onTitle,
              child: Text(
                page?.titleLabel ?? '',
                style: TextStyle(
                  fontSize: _titleSize,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: palette.ink,
                ),
              ),
            ),
            if (under.isNotEmpty)
              Text(
                under,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.25,
                  color: palette.ink3,
                ),
              ),
          ],
        ),
      ),
      actions: [
        _BarButton(
          glyph: Glyphs.thread,
          label: 'Threads',
          shows: false,
          count: threads,
          on: listOpen,
          ghost: true,
          // As tall as the phone's other bar buttons (`.phone .appbar
          // .tbtn`).
          height: 32,
          onPressed: onList,
        ),
      ],
    );
  }
}

/// A button of the page's bar (design page 9's `.tbtn`): its icon, its
/// words while it [shows] them, with its tip while it doesn't, and its
/// [count], when it has one; on the raised ground, or on none until
/// hovered as a [ghost] one, and in the ink while [on], as a toggle; 28
/// points tall, unless given its [height]. A toggle whose look stays is
/// [toggled] for screen readers alone. A new icon crosses into the old one,
/// as a small change of state does (motion.md).
class _BarButton extends StatefulWidget {
  const _BarButton({
    required this.glyph,
    required this.label,
    required this.on,
    required this.onPressed,
    this.shows = true,
    this.count,
    this.ghost = false,
    this.height = 28,
    this.toggled,
  });

  final GlyphData glyph;
  final String label;
  final bool shows;
  final int? count;
  final bool on;
  final bool ghost;
  final double height;
  final VoidCallback onPressed;

  /// Whether it is toggled on, as screen readers tell it, when its look
  /// doesn't: [on] otherwise.
  final bool? toggled;

  @override
  State<_BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<_BarButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, hover, ink) = switch (widget) {
      _BarButton(on: true) => (
        palette.ink,
        Color.lerp(palette.ink, palette.page, .12)!,
        palette.page,
      ),
      _BarButton(ghost: true) => (
        palette.hoverRaised.withValues(alpha: 0),
        palette.hoverRaised,
        palette.ink2,
      ),
      _ => (palette.hoverRaised, palette.accentSoft, palette.ink),
    };
    final count = widget.count;
    final button = TouchTarget(
      child: Semantics(
        button: true,
        toggled: widget.toggled ?? widget.on,
        label: widget.shows ? null : widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: StateFade(
              on: _hovered,
              builder: (context, t, row) => Container(
                height: widget.height,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: Color.lerp(ground, hover, t),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: row,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  AnimatedSwitcher(
                    duration: Motion.of(context).short,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    child: Glyph(
                      key: ValueKey(widget.glyph),
                      widget.glyph,
                      size: 14,
                      color: ink,
                    ),
                  ),
                  if (widget.shows)
                    Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        fontWeight: FontWeight.w500,
                        height: 1,
                        color: ink,
                      ),
                    ),
                  if (count != null)
                    Container(
                      constraints: const BoxConstraints(minWidth: 16),
                      height: 16,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.on ? palette.page : palette.hoverRaised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 1,
                          color: palette.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.shows
        ? button
        : Tooltip(message: widget.label, child: button);
  }
}

/// The bar's parts, as [_BarLayout] places them.
enum _BarPart { title, changes, buttons }

/// Lays the bar out as a row [gap] apart: the buttons at its end, whole;
/// what changed before them, whole while it fits, cut short once the panel
/// is too narrow for it; and what the page is in the room left, cut first.
class _BarLayout extends MultiChildLayoutDelegate {
  _BarLayout({required this.gap});

  final double gap;

  @override
  void performLayout(Size size) {
    Offset centred(Size child, double left) =>
        Offset(left, (size.height - child.height) / 2);
    final loose = BoxConstraints(maxHeight: size.height);
    final buttons = layoutChild(
      _BarPart.buttons,
      loose.copyWith(maxWidth: size.width),
    );
    var end = math.max(0.0, size.width - buttons.width);
    positionChild(_BarPart.buttons, centred(buttons, end));
    if (hasChild(_BarPart.changes)) {
      final changes = layoutChild(
        _BarPart.changes,
        loose.copyWith(maxWidth: math.max(0.0, end - gap)),
      );
      end = math.max(0.0, end - gap - changes.width);
      positionChild(_BarPart.changes, centred(changes, end));
    }
    final title = layoutChild(
      _BarPart.title,
      BoxConstraints.tightFor(
        width: math.max(0.0, end - gap),
      ).copyWith(maxHeight: size.height),
    );
    positionChild(_BarPart.title, centred(title, 0));
  }

  @override
  bool shouldRelayout(_BarLayout oldDelegate) => oldDelegate.gap != gap;
}

/// [child], opening down in its place as it comes, what's below gliding
/// down, and folding away there once not [open], then [onGone] (motion.md,
/// *The rule*), as a new note's card in the margin does. One that doesn't
/// [grow] is there whole from the start, and only folds away, as a deleted
/// note's card does.
class _Grow extends StatefulWidget {
  const _Grow({
    required this.open,
    required this.onGone,
    required this.child,
    this.grows = true,
  });

  final bool open;
  final VoidCallback onGone;
  final Widget child;

  /// Whether it opens as it comes.
  final bool grows;

  @override
  State<_Grow> createState() => _GrowState();
}

class _GrowState extends State<_Grow> with SingleTickerProviderStateMixin {
  late final AnimationController _growth =
      AnimationController(vsync: this, value: widget.grows ? 0 : 1)
        ..addStatusListener((status) {
          if (status.isDismissed) _gone();
        });

  /// Tells its parent it is gone: at once as its fold ends, and once the
  /// frame is done when it ends as it builds, as a fold that takes no time
  /// does under reduced motion, so that what the parent changes comes after
  /// the build.
  void _gone() {
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      widget.onGone();
      return;
    }
    binding.addPostFrameCallback((_) {
      if (mounted) widget.onGone();
    });
  }

  late final CurvedAnimation _growing = Motion.curved(_growth);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _growth.duration = Motion.of(context).medium;
    if (widget.open && _growth.status.isDismissed) unawaited(_growth.forward());
  }

  @override
  void didUpdateWidget(_Grow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open == oldWidget.open) return;
    if (widget.open) {
      unawaited(_growth.forward());
      return;
    }
    unawaited(_growth.reverse());
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) _gone();
  }

  @override
  void dispose() {
    _growing.dispose();
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.open,
    child: FadeTransition(
      opacity: _growing,
      child: FoldTransition(
        sizeFactor: _growing,
        alignment: Alignment.topLeft,
        child: widget.child,
      ),
    ),
  );
}

/// What the element at [path] is called, as a note on it says it: as
/// [elementNameOf] says it, from its [text] and the tag its path ends on.
String elementTitleOf(String text, String path) =>
    elementNameOf(text, tagOfPath(path));

/// What lies over the page (design page 9's `.dlist`): the page's whole
/// room, raised over it, holding the list from the bar's Threads given the
/// window or docked, or, on the phone, a question picked from the sheet.
class _ListOver extends StatelessWidget {
  const _ListOver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        boxShadow: palette.shadow2,
      ),
      // Over the page, it takes every tap.
      child: GestureDetector(behavior: HitTestBehavior.opaque, child: child),
    );
  }
}

/// What's on the page, as the list over it, or [inSheet], on the phone, in the
/// sheet, as tall as it is up to the sheet's room (design page 9, *Its
/// threads*): its open questions first, each with its code and its
/// question, where it stands, and what it's on at which state; then its
/// threads in page order, each with its first line, its replies, a dot
/// before them while one is a reply you haven't read, and what it's on at
/// which state, those whose element is gone last; then Resolved, folded to
/// how many, which a click opens. Picking one shows it, and takes the page
/// to it. With no threads, it says how to pin one.
class _PageList extends HookConsumerWidget {
  const _PageList({super.key, required this.page, this.inSheet = false});

  final PageId page;
  final bool inSheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final reading = ref.watch(pageReadingProvider(page));
    final view = ref.watch(pageViewProvider(page)).value;
    final resolvedOpen = useState(false);
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final notes = notesInPageOrder(view?.notes ?? const [], reading);
    final threads = [
      for (final note in notes)
        if (note.open) note,
    ];
    final resolved = [
      for (final note in notes)
        if (!note.open) note,
    ];
    final row = ref.watch(agentPageProvider(page));
    Widget rowOf(PageNote note) => _ListRow(
      key: ValueKey(note.id),
      glyph: Glyphs.thread,
      text: note.words.split('\n').first,
      stands: standsOf(note, row),
      unread: note.unread,
      on: onLineOf(
        elementTitleOf(note.text, note.path),
        reading.gone(note.id) ? 'Gone' : reading.nameOf(note.address),
      ),
      faded: !note.open || reading.gone(note.id),
      onTap: () => panel.showOnPage(PageNoteShows(note.id)),
    );
    return ListView(
      shrinkWrap: inSheet,
      padding: inSheet
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(10, 8, 10, 8),
      children: [
        if (inSheet && row != null)
          _SheetNotesBar(
            page: row,
            toSend: ref.watch(pageNotesToSendProvider(page)),
          ),
        if (questions.isNotEmpty) ...[
          _Section(label: 'Questions', count: '${questions.length}'),
          for (final question in questions)
            if (pageStandsOf(
                  question,
                  ref.watch(agentNameProvider(question.chat)),
                )
                case (:final stands, :final after))
              _ListRow(
                key: ValueKey(question.id),
                glyph: Glyphs.decide,
                accent: true,
                text:
                    '${question.codeLabel} · '
                    '${listed[question.id] ?? question.topicLabel}',
                stands: stands,
                on: [
                  onLineOf(
                    reading.questionsOn[question.id],
                    reading.nameOf(question.pageAt ?? ''),
                  ),
                  ?after,
                ].where((part) => part.isNotEmpty).join(' · '),
                // On the phone, a question opens on its own screen, as Needs
                // you opens it.
                onTap: phone
                    ? () => ref
                          .read(phoneDecisionProvider.notifier)
                          .open(question.id)
                    : () => panel.showOnPage(PageQuestionShows(question.id)),
              ),
        ],
        _Section(
          label: 'Threads',
          count: threads.isEmpty ? '0' : '${threads.length}, in page order',
        ),
        if (threads.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              phone
                  ? 'Long-press anything on the page to pin a note to it.'
                  : 'Turn Note on and click anything on the page to pin a '
                        'note to it, or Ctrl+click it.',
              style: TextStyle(
                fontSize: FontSizes.xs,
                height: 1.4,
                color: palette.ink3,
              ),
            ),
          ),
        for (final note in threads) rowOf(note),
        if (resolved.isNotEmpty) ...[
          _ResolvedRow(
            count: resolved.length,
            open: resolvedOpen.value,
            onTap: () => resolvedOpen.value = !resolvedOpen.value,
          ),
          Fold(
            child: resolvedOpen.value
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final note in resolved) rowOf(note)],
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

/// Where [note] stands, as a list's row and a folded card say it after its
/// first line: `Waits` while words of yours in it wait for Send notes on
/// [page], its row (S81), else its replies ([repliesOf]).
String standsOf(PageNote note, AgentPage? page) =>
    page != null && note.waitsOn(page) ? 'Waits' : repliesOf(note);

/// The head of the page's list in its sheet, on the phone (S81): the notes'
/// switch at its start, its tip on a long press, and at its end Send notes
/// with its words while your notes wait on [page], [toSend] of them.
class _SheetNotesBar extends StatelessWidget {
  const _SheetNotesBar({required this.page, required this.toSend});

  final AgentPage page;
  final int toSend;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 2, _navUnder),
    child: SizedBox(
      height: _navHeight,
      child: Row(
        children: [
          _NotesSwitch(page: page),
          const Spacer(),
          _SendNotes(page: page, count: toSend, shows: true),
        ],
      ),
    ),
  );
}

/// How many replies [note]'s agent wrote in it, as a list's row and a
/// folded card say it: none for none.
String repliesOf(PageNote note) {
  final replies = note.thread
      .where((entry) => entry.kind == PageEntryKind.reply)
      .length;
  return switch (replies) {
    0 => '',
    1 => '1 reply',
    _ => '$replies replies',
  };
}

/// [replies], how many a thread has, as its row and its folded card say
/// it, led by a dot while one is a reply you haven't read (design page 9's
/// `.c .new`).
class _Replies extends StatelessWidget {
  const _Replies(this.replies, {required this.unread, required this.style});

  final String replies;
  final bool unread;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(replies, style: style);
    if (!unread) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const UnreadDot(),
        const SizedBox(width: UnreadDot.gap),
        text,
      ],
    );
  }
}

/// Reads [note]'s replies while what calls it [shows] them whole and one
/// is a reply you haven't read, one that comes meanwhile too, as long as
/// the pane is [active] (design page 9, *At rest*, How it behaves 2; L51):
/// their dot goes on every device. Returns the replies it marks as ones
/// you hadn't read: each that was while it showed them whole, until it
/// no longer does.
Set<String> _useReplies(
  WidgetRef ref,
  PageId page,
  PageNote? note, {
  required bool shows,
  required bool active,
}) {
  final marked = useRef(const <String>{});
  if (!shows || note == null) {
    marked.value = const {};
  } else if (note.unread) {
    marked.value = {...marked.value, ...note.unreadReplies};
  }
  final id = note?.id;
  final reads = shows && active && (note?.unread ?? false);
  useEffect(() {
    if (reads && id != null) unawaited(_readIn(ref, page, id));
    return null;
  }, [page, id, reads]);
  return marked.value;
}

/// Deletes your note or write [note] on [page] as it waits for Send notes
/// (S81): one the server refuses, as one sent meanwhile, is reported.
Future<void> _deleteIn(WidgetRef ref, PageId page, String? note) async {
  if (note == null) return;
  await _reported(
    ref.read(backendProvider).deletePageNote(page, note),
    'while deleting a note',
  );
}

/// Turns [page]'s notes the other way, as its switch does (S81): to at
/// once, what waits goes.
Future<void> _turnNotes(WidgetRef ref, AgentPage page) => _reported(
  ref
      .read(backendProvider)
      .setPageNotes(
        page.id,
        page.notes == PageNotes.together
            ? PageNotes.atOnce
            : PageNotes.together,
      ),
  "while turning a page's notes",
);

/// Send notes on [page] (S81).
Future<void> _sendNotes(WidgetRef ref, PageId page) => _reported(
  ref.read(backendProvider).sendPageNotes(page),
  "while sending a page's notes",
);

/// Waits for [future], reporting what it throws, as [doing].
Future<void> _reported(Future<void> future, String doing) async {
  try {
    await future;
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
  }
}

/// The notes' switch in a page's bar, docked and given the window, and at
/// the head of its sheet's list on the phone (S81; decisions.md, *A page's
/// notes go together or at once*): an icon with its tip, as an item's
/// actions are (shell.md), which shows the page's way with your notes,
/// Together's layers or At once's bolt, the one crossing into the other as
/// it turns; a click turns it.
class _NotesSwitch extends ConsumerWidget {
  const _NotesSwitch({required this.page});

  final AgentPage page;

  /// Its tips, Together's and At once's.
  static const together = 'Notes go together, until Send notes';
  static const atOnce = 'Notes go at once';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goesTogether = page.notes == PageNotes.together;
    return _BarButton(
      glyph: goesTogether ? Glyphs.together : Glyphs.faster,
      label: goesTogether ? together : atOnce,
      shows: false,
      on: false,
      toggled: goesTogether,
      ghost: true,
      onPressed: () => unawaited(_turnNotes(ref, page)),
    );
  }
}

/// Send notes, with how many of your notes on [page] wait to be sent,
/// [count] (S81): on the raised ground, its words while it [shows] them, as
/// given the window and on the phone, else its icon and count with its tip.
/// It opens in place as the first note waits, what's beside it giving way,
/// and folds away once they're sent or the notes go at once (motion.md,
/// *The rule*); [gap] stands between it and what it follows, and goes with
/// it.
class _SendNotes extends ConsumerWidget {
  const _SendNotes({
    required this.page,
    required this.count,
    required this.shows,
    this.gap = 0,
  });

  final AgentPage? page;
  final int count;
  final bool shows;
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    return Fold(
      axis: Axis.horizontal,
      fades: true,
      child: page == null || page.notes != PageNotes.together || count == 0
          ? null
          : Padding(
              padding: EdgeInsetsDirectional.only(start: gap),
              child: _BarButton(
                glyph: Glyphs.send,
                label: 'Send notes',
                shows: shows,
                count: count,
                on: false,
                onPressed: () => unawaited(_sendNotes(ref, page.id)),
              ),
            ),
    );
  }
}

/// Tells the server you read note [note]'s replies on [page]: a call it
/// doesn't take leaves the mark, and is reported.
Future<void> _readIn(WidgetRef ref, PageId page, String note) async {
  try {
    await ref.read(backendProvider).readPageNote(page, note);
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription("while marking a note's replies read"),
      ),
    );
  }
}

/// What a thread or a question is on, at [state], as its row and its card
/// say it: `On “Mark all read” · Coming back`, or its state alone for an
/// element with no name.
String onLineOf(String? element, String state) => switch (element) {
  final element? when element.isNotEmpty => 'On “$element” · $state',
  _ => state,
};

/// A part's heading in the list (design page 9's `.dl-h`), with how many
/// it holds.
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.3,
      color: palette.ink3,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        spacing: 6,
        children: [
          Text(
            label.toUpperCase(),
            style: style.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: .08 * FontSizes.xs,
            ),
          ),
          Text(count, style: style),
        ],
      ),
    );
  }
}

/// A row of the list (design page 9's `.dl-r`): its icon, its words and
/// where it stands, a thread's led by a dot while a reply in it is one you
/// haven't read, and under them what it's on at which state.
class _ListRow extends HookWidget {
  const _ListRow({
    super.key,
    required this.glyph,
    required this.text,
    required this.stands,
    required this.on,
    required this.onTap,
    this.unread = false,
    this.accent = false,
    this.faded = false,
  });

  final GlyphData glyph;
  final String text;
  final String stands;
  final String on;
  final VoidCallback onTap;

  /// Whether a reply in its thread is one you haven't read.
  final bool unread;

  /// Whether its icon is in the accent, as a question's.
  final bool accent;

  /// Whether it is done with, resolved or gone: its words muted.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: row,
            ),
            child: DefaultTextStyle.merge(
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 16,
                    height: 18,
                    child: Center(
                      child: Glyph(
                        glyph,
                        size: 13,
                        color: accent ? palette.accent : palette.ink3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 1,
                      children: [
                        Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Text(
                                text,
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  height: 1.45,
                                  color: faded ? palette.ink3 : palette.ink,
                                ),
                              ),
                            ),
                            if (stands.isNotEmpty)
                              _Replies(stands, unread: unread, style: small),
                          ],
                        ),
                        Text(on, style: small),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The list's foot (design page 9's `.dl-f`): Resolved and how many, folded
/// until a click opens them under it.
class _ResolvedRow extends StatelessWidget {
  const _ResolvedRow({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        expanded: open,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                spacing: 8,
                children: [
                  AnimatedRotation(
                    turns: open ? .25 : 0,
                    duration: Motion.of(context).short,
                    curve: Motion.curve,
                    child: Glyph(
                      Glyphs.chevronRight,
                      size: 13,
                      color: palette.ink4,
                    ),
                  ),
                  Text(
                    'Resolved · $count',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first question [entry]'s version opened on [page], when the window
/// has it.
DecisionId? _firstOpened(WidgetRef ref, AgentPage? page, PageEntry entry) {
  if (page == null || entry.opened.isEmpty) return null;
  final code = entry.opened.first.toLowerCase();
  return ref
      .read(decisionsProvider)
      .value
      ?.where(
        (each) =>
            each.project == page.project &&
            each.topic == page.topic &&
            each.code.toLowerCase() == code,
      )
      .firstOrNull
      ?.id;
}

/// How much of the page's room the sheet takes at most, on the phone, from its
/// foot (design page 9, *Its threads*): its lower half, above which a
/// note's element is brought.
const _sheetShare = .5;

/// The sheet's insets (page 9's `.psheet`), its top's alone, the room its
/// grab takes with what stands above and under it (`.grab`), and the gap
/// between what it holds.
const _sheetTop = 6.0;
const _sheetInsets = EdgeInsets.fromLTRB(12, _sheetTop, 12, 16);
const _grabRoom = 12.0;
const _sheetGap = 4.0;

/// A thread's head in the sheet (`.ps-nav`): its buttons' height, and the
/// room under them.
const _navHeight = 28.0;
const _navUnder = 4.0;

/// How far in a thread or a note stands on the sheet itself, with no box
/// of its own (`.psheet .card`): its top's alone, and its sides'.
const _onSheetTop = 2.0;
const _onSheetSide = 2.0;

/// How far down the sheet its thread's first line stands, at its middle
/// (a card's `.on`), which the light line rises from.
const _sheetFirstLine =
    _sheetTop +
    _grabRoom +
    _sheetGap +
    _navHeight +
    _navUnder +
    _sheetGap +
    _onSheetTop +
    FontSizes.xs * 1.35 / 2;

/// The sheet a page's threads come up in on the phone, over the page's lower
/// half, the page in sight above it (design page 9, *Its
/// threads* and *A thread*; L55): on the surface, raised, its top corners
/// round, with its grab, holding [child], the list, a thread or a new
/// note, as tall as it is up to [_sheetShare] of the room, one
/// cross-fading into the next as the sheet glides to its height. It rises
/// from the room's foot as it comes, and goes back down once [child] is
/// null, holding what it held (motion.md, *Phone*). It stands on the
/// phone's keyboard while that is up (L56). While it holds
/// something, [line] draws the light line from it, told where the sheet
/// stands in the room and what tells it moved. It follows a swipe on its
/// grab or its head, as the popover's sheet does ([SheetSwipe]), and a
/// swipe that closes it, or a tap on the page above it, calls [onClose]
/// (L97).
class _PageSheet extends StatefulWidget {
  const _PageSheet({
    required this.child,
    required this.line,
    required this.onClose,
  });

  final Widget? child;
  final Widget Function(Rect? Function() sheet, Listenable moving) line;
  final VoidCallback onClose;

  @override
  State<_PageSheet> createState() => _PageSheetState();
}

class _PageSheetState extends State<_PageSheet>
    with SingleTickerProviderStateMixin {
  /// Where it is on its rise, from the room's foot at 0 to its place at 1:
  /// on the one curve as it rises and goes back down, and with the finger
  /// as a swipe takes it.
  late final AnimationController _rise = AnimationController(vsync: this)
    ..addStatusListener((status) {
      // Down, it lets what it held go.
      if (status.isDismissed && mounted) setState(() {});
    });
  late final Animation<Offset> _slide = _rise.drive(
    Tween(begin: const Offset(0, 1), end: Offset.zero),
  );

  /// Where and when a touch went down on the page above it.
  PointerDownEvent? _downAbove;

  /// What it holds, kept as it goes back down.
  late Widget? _held = widget.child;

  /// The sheet itself, and a tick each time it is laid out, as its height
  /// glides.
  final _panel = GlobalKey();
  final _laidOut = ValueNotifier(0);
  late final Listenable _moving = Listenable.merge([_rise, _laidOut]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rise.duration = Motion.of(context).medium;
    if (widget.child != null && _rise.isDismissed) _up();
  }

  @override
  void didUpdateWidget(_PageSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child case final child?) {
      _held = child;
      if (!_rise.isForwardOrCompleted) _up();
    } else if (_rise.isForwardOrCompleted) {
      // From where it is, on the one curve.
      unawaited(_rise.animateBack(0, curve: Motion.curve));
    }
  }

  @override
  void dispose() {
    _laidOut.dispose();
    _rise.dispose();
    super.dispose();
  }

  /// To its place from where it is, on the one curve.
  void _up() => unawaited(_rise.animateTo(1, curve: Motion.curve));

  /// Takes the sheet down by [delta], as a swipe does, or back up to its
  /// place, and closes it once it gets to the foot.
  void _follow(double delta) {
    final height = _panel.currentContext?.size?.height;
    if (widget.child == null || height == null || height == 0) return;
    final to = SheetSwipe.follow(_rise.value, height, delta);
    if (to == null) return widget.onClose();
    _rise.value = to;
  }

  /// Let go at [velocity] down, it closes or settles back.
  void _let(double velocity) {
    if (widget.child == null) return;
    if (SheetSwipe.closes(_rise.value, velocity)) return widget.onClose();
    _up();
  }

  /// A touch went down outside the sheet: on the page above it, when it is
  /// in the sheet's room, and not on the page's bar.
  void _downOutside(PointerDownEvent event) {
    final room = context.findRenderObject();
    final above =
        room is RenderBox &&
        room.hasSize &&
        (Offset.zero & room.size).contains(room.globalToLocal(event.position));
    _downAbove = above ? event : null;
  }

  /// A touch that went down on the page above lifted: a tap, lifting soon
  /// and near where it went down, closes the sheet, and a scroll or a long
  /// press leaves it.
  void _upOutside(PointerUpEvent event) {
    final down = _downAbove;
    _downAbove = null;
    if (down == null || widget.child == null) return;
    if ((event.position - down.position).distance >= kTouchSlop ||
        event.timeStamp - down.timeStamp >= kLongPressTimeout) {
      return;
    }
    widget.onClose();
  }

  /// Where the sheet stands in its room now, as it moves; null while it
  /// isn't laid out.
  Rect? _sheetAt() {
    final panel = _panel.currentContext?.findRenderObject();
    final room = context.findRenderObject();
    if (panel is! RenderBox || room is! RenderBox || !panel.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      panel.getTransformTo(room),
      Offset.zero & panel.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final held = widget.child ?? (_rise.isDismissed ? null : _held);
    if (held == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final content = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [
          for (final each in previous)
            Positioned(left: 0, top: 0, right: 0, child: each),
          ?current,
        ],
      ),
      child: held,
    );
    // The keyboard, up, pushes it up to stand on it (L56).
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return LayoutBuilder(
      builder: (context, room) => Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: keyboard,
            // Below the room's foot, it doesn't show. A tap outside it, on
            // the page above, closes it.
            child: TapRegion(
              onTapOutside: _downOutside,
              onTapUpOutside: _upOutside,
              child: ClipRect(
                clipper: const _AboveFoot(),
                child: SlideTransition(
                  position: _slide,
                  child: _LaidOut(
                    onLaidOut: () => _laidOut.value++,
                    child: ConstrainedBox(
                      key: _panel,
                      constraints: BoxConstraints(
                        maxHeight: room.maxHeight * _sheetShare,
                      ),
                      child: Semantics(
                        container: true,
                        explicitChildNodes: true,
                        label: "The page's sheet",
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                            boxShadow: palette.shadow2,
                          ),
                          // Over the page, it takes every tap on it, and
                          // follows a swipe on its grab or its head, what
                          // scrolls in it taking its own.
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onVerticalDragUpdate: (details) =>
                                _follow(details.primaryDelta!),
                            onVerticalDragEnd: (details) =>
                                _let(details.velocity.pixelsPerSecond.dy),
                            child: Padding(
                              padding: _sheetInsets,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _grab,
                                  const SizedBox(height: _sheetGap),
                                  Flexible(
                                    // Reduced motion takes its height at once:
                                    // an AnimatedSize given no time lays itself
                                    // out again as it lays out.
                                    child: motion.medium == Duration.zero
                                        ? content
                                        : AnimatedSize(
                                            duration: motion.medium,
                                            curve: Motion.curve,
                                            alignment: Alignment.topCenter,
                                            child: content,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(child: widget.line(_sheetAt, _moving)),
          ),
        ],
      ),
    );
  }
}

/// Clips what stands below its foot, and nothing above or beside it, where
/// a raised sheet's shadow falls.
class _AboveFoot extends CustomClipper<Rect> {
  const _AboveFoot();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, -size.height, 2 * size.width, size.height);

  @override
  bool shouldReclip(_AboveFoot oldClipper) => false;
}

/// The sheet's grab (page 9's `.grab`), in its room: 2 px above it, and the
/// rest of [_grabRoom] under it.
const _grab = SheetGrab(margin: EdgeInsets.only(top: 2, bottom: _grabRoom - 6));

/// [child], telling [onLaidOut] each time it is laid out.
class _LaidOut extends SingleChildRenderObjectWidget {
  const _LaidOut({required this.onLaidOut, super.child});

  final VoidCallback onLaidOut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLaidOut(onLaidOut);

  @override
  void updateRenderObject(BuildContext context, _RenderLaidOut renderObject) {
    renderObject.onLaidOut = onLaidOut;
  }
}

class _RenderLaidOut extends RenderProxyBox {
  _RenderLaidOut(this.onLaidOut);

  VoidCallback onLaidOut;

  @override
  void performLayout() {
    super.performLayout();
    onLaidOut();
  }
}

/// A note's thread in the sheet, on the phone (design page 9, *A thread*): its
/// head, then the thread on the sheet itself, as its card in the margin
/// holds it but with no box of its own, and its field, the one box
/// (decisions.md, *A note is its thread*). Showing, its replies are read.
class _SheetThread extends HookConsumerWidget {
  const _SheetThread({
    super.key,
    required this.page,
    required this.note,
    required this.active,
    required this.onShowVersion,
  });

  final PageId page;
  final String note;

  /// Whether the pane shows: only then are its replies read.
  final bool active;

  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final notes = view?.notes ?? const <PageNote>[];
    final found = notes.where((each) => each.id == note).firstOrNull;
    final unread = _useReplies(ref, page, found, shows: true, active: active);
    // The open threads in page order, as the list has them, which ‹ and ›
    // step through.
    final open = [
      for (final each in notesInPageOrder(notes, reading))
        if (each.open) each.id,
    ];
    final at = open.indexOf(note);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetNav(
          onBack: () => panel.showOnPage(const PageList()),
          at: at < 0 ? null : (at, open.length),
          resolved: switch (found?.resolvedIn) {
            null => null,
            0 => 'Resolved',
            final version => 'Resolved in v$version',
          },
          onStep: (by) =>
              panel.showOnPage(PageNoteShows(open[(at + by) % open.length])),
        ),
        const SizedBox(height: _sheetGap),
        if (found != null) ...[
          Flexible(
            // At its foot, it follows what comes in (L69).
            child: FollowsFoot(
              entries: found.thread.length,
              padding: const EdgeInsets.fromLTRB(
                _onSheetSide,
                _onSheetTop,
                _onSheetSide,
                0,
              ),
              child: Semantics(
                container: true,
                label: 'Your note on ${elementTitleOf(found.text, found.path)}',
                child: _CardThread(
                  page: page,
                  note: found,
                  unread: unread,
                  onShowVersion: onShowVersion,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _onSheetSide),
            child: _NoteField(page: page, note: found.id, open: found.open),
          ),
        ],
      ],
    );
  }
}

/// A thread's head in the sheet (page 9's `.ps-nav`): ‹ Threads, back to
/// the list; and, for an open thread, which it is of the open ones in page
/// order, as `1 of 3`, with ‹ and › to the one before and the one after,
/// round from the last to the first; for a resolved one, in their place,
/// what resolved it.
class _SheetNav extends StatelessWidget {
  const _SheetNav({
    required this.onBack,
    required this.at,
    required this.resolved,
    required this.onStep,
  });

  final VoidCallback onBack;

  /// Which it is, from 0, and of how many; null for one that isn't open.
  final (int, int)? at;

  /// What resolved it, as `Resolved in v2`; null while it is open.
  final String? resolved;

  /// Steps by one, back or on.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, _navUnder),
      child: SizedBox(
        height: _navHeight,
        child: Row(
          spacing: 10,
          children: [
            _BackToThreads(onTap: onBack),
            const Spacer(),
            if (resolved case final resolved? when at == null)
              Text(resolved, style: small),
            if (at case (final index, final count)) ...[
              Text('${index + 1} of $count', style: small),
              _StepButton(
                label: 'The thread before',
                back: true,
                onTap: () => onStep(-1),
              ),
              _StepButton(label: 'The thread after', onTap: () => onStep(1)),
            ],
          ],
        ),
      ),
    );
  }
}

/// ‹ Threads, back to the page's list in the sheet (page 9's
/// `.ps-nav .bk`).
class _BackToThreads extends StatelessWidget {
  const _BackToThreads({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: 'Back to the threads',
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            // Its chevron stands a little out, as page 9 draws it.
            child: Transform.translate(
              offset: const Offset(-4, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Glyph(Glyphs.back, size: 13, color: palette.ink2),
                  Text(
                    'Threads',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      fontWeight: FontWeight.w500,
                      color: palette.ink2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ‹ or › in a thread's head in the sheet (page 9's `.ps-nav .ib`): its
/// chevron on the raised ground, with its tip.
class _StepButton extends HookWidget {
  const _StepButton({
    required this.label,
    required this.onTap,
    this.back = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Whether it is ‹, its chevron turned back.
  final bool back;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return Tooltip(
      message: label,
      child: TouchTarget(
        child: Semantics(
          button: true,
          label: label,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              onTap: onTap,
              child: StateFade(
                on: hovered.value,
                builder: (context, t, glyph) => Container(
                  width: _navHeight,
                  height: _navHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.hoverRaised,
                      palette.accentSoft,
                      t,
                    ),
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: glyph,
                ),
                child: RotatedBox(
                  quarterTurns: back ? 2 : 0,
                  child: Glyph(
                    Glyphs.chevronRight,
                    size: 13,
                    color: palette.ink2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A version's entry in a note's thread (the decisions page's *Its thread*,
/// How it behaves 3): the version, how many changes it made from the one
/// before, as rendered, once compared, and the questions it opened; the
/// latest's with Show, which takes the page to what it changed.
class _VersionEntry extends ConsumerWidget {
  const _VersionEntry({
    required this.page,
    required this.entry,
    required this.latest,
    required this.onShow,
  });

  final PageId page;
  final PageEntry entry;
  final bool latest;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = entry.version ?? 0;
    final changes = version > 1
        ? ref.watch(pageChangesProvider((page, version - 1, version))).value
        : null;
    final parts = [
      if (changes != null && changes.count > 0)
        '${changes.count} ${changes.count == 1 ? 'change' : 'changes'}',
      if (entry.opened.isNotEmpty)
        '${entry.opened.map((code) => code.toUpperCase()).join(', ')} opened',
    ];
    final style = TextStyle(
      fontSize: FontSizes.s,
      height: InfoLineRow.height,
      color: Palette.of(context).ink2,
    );
    // The latest's Show follows its line's words.
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: InfoLineRow(
        glyph: Glyphs.history,
        what: 'v$version',
        detail: parts.isEmpty ? null : InfoDetail.plain(parts.join(' · ')),
        trailing: latest
            ? QueueLink(label: 'Show v$version', style: style, onTap: onShow)
            : null,
      ),
    );
  }
}

/// A note's field, at its card's foot in the margin, or its thread's in the
/// sheet (design page 9's `.fld`): the one message box (A70), in a card's
/// look, your words in it, which open the note again once resolved, kept
/// for the note while the app runs; Enter sends on the desktop. Under it,
/// why the last didn't go, when it didn't.
class _NoteField extends HookWidget {
  const _NoteField({
    required this.page,
    required this.note,
    required this.open,
  });

  final PageId page;
  final String note;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final refusal = useState<String?>(null);
    final refused = switch (refusal.value) {
      final reason? => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Not sent: $reason',
          style: TextStyle(
            fontSize: FontSizes.xs,
            height: 1.35,
            color: palette.ink3,
          ),
        ),
      ),
      null => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Consumer(
          builder: (context, ref, _) => MessageBox(
            draft: replyDraft(page, note),
            look: BoxLook.card,
            takesImages: false,
            send: BoxSend.whileWritten,
            growsUp: false,
            hint: open ? 'Reply…' : 'Write here and the note opens again',
            onSend: (words, _) async {
              refusal.value = null;
              await ref
                  .read(backendProvider)
                  .writeInPageNote(page, note, words.trim());
            },
            onNotSent: (reason) {
              if (context.mounted) refusal.value = reason;
            },
          ),
        ),
        ?refused,
      ],
    );
  }
}

/// What the box a reply to [page]'s note [note] is written in is known
/// by, which keeps it while the app runs.
Object replyDraft(PageId page, String note) => ('reply', page, note);

/// What the box a new note on [page] is written in is known by, which keeps
/// it while the app runs, through Escape and a click elsewhere, until it
/// goes.
Object newNoteDraft(PageId page) => ('new note', page);

/// A page's question beside the drawing (the decisions page's next version
/// state): the decision, with Back to the page's list, its replies seen
/// while it shows, as in the panel.
class _PageQuestion extends HookConsumerWidget {
  const _PageQuestion({
    required this.page,
    required this.id,
    required this.active,
  });

  final PageId page;
  final DecisionId id;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    useDecisionSeen(ref, id, versions: true, showing: active);
    final fromNote = ref.watch(
      decisionsProvider.select(
        (decisions) => decisions.value
            ?.where((each) => each.id == id)
            .firstOrNull
            ?.fromNote,
      ),
    );
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final note = fromNote == null
        ? null
        : view?.notes.where((each) => each.id == fromNote).firstOrNull;
    return DecisionPane(
      id: id,
      onPage: true,
      threadFrom: note == null
          ? null
          : _FromNote(note: note, name: reading.nameOf(note.address)),
    );
  }
}

/// The line a page's question's thread starts with: the note it came from,
/// at its state, and what resolved it (the decisions page's next version
/// state, "From your note on rule 7"). An info line, whose note is cut
/// short before its state and resolve, as the composer's head keeps its
/// state, down to nothing; then its state and resolve are cut short too,
/// so that a state's long name fits beside the page (L73).
class _FromNote extends StatelessWidget {
  const _FromNote({required this.note, required this.name});

  /// The glyph's size, and the room between the line's parts.
  static const _glyph = 14.0;
  static const _gap = 8.0;

  final PageNote note;

  /// The name of the state it was written at.
  final String name;

  @override
  Widget build(BuildContext context) {
    final resolved = switch (note.resolvedIn) {
      null => '',
      0 => ' · resolved',
      final version => ' · resolved in v$version',
    };
    final palette = Palette.of(context);
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: FontSizes.s,
        height: InfoLineRow.height,
        color: palette.ink3,
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: LineBox(
        fontSize: FontSizes.s,
        height: InfoLineRow.height,
        child: LayoutBuilder(
          builder: (context, room) => Row(
            spacing: _gap,
            children: [
              Glyph(Glyphs.message, size: _glyph, color: palette.ink4),
              Flexible(
                child: Text(
                  'From your note on ${elementTitleOf(note.text, note.path)}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              // Once the note is cut to nothing, its state gives way too.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(0, room.maxWidth - _glyph - 2 * _gap),
                ),
                child: Text('$name$resolved'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The page's margin, given the window (design page 9's `.margin`; L47):
/// the cards of what shows at the page's state, or the question one of
/// them opened, cross-fading in.
class _Margin extends StatelessWidget {
  const _Margin({
    required this.page,
    required this.shows,
    required this.active,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.laidWidth,
    required this.cards,
    required this.onShowVersion,
    this.composer,
  });

  final PageId page;
  final PageShows shows;
  final bool active;
  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;

  /// How wide the page is laid out, in the window's points.
  final double pageWidth;

  /// Where the cards were laid out last, by their keys.
  final ValueNotifier<Map<String, Rect>> cards;

  final VoidCallback onShowVersion;

  /// A new note's card, level with what you clicked, [top] down the page's
  /// room.
  final ({double top, Widget child})? composer;

  /// How wide its cards are laid out: as wide as it rests, while it
  /// narrows or widens with the panel (L95).
  final double laidWidth;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: "The page's margin",
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: PixelBorder.of(
            context,
            left: BorderSide(color: palette.line),
          ),
        ),
        // Laid out once at the width it rests at, as the page is (L45),
        // while the margin narrows or widens with the panel around it.
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: laidWidth,
            maxWidth: laidWidth,
            child: AnimatedSwitcher(
              duration: motion.medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: switch (shows) {
                PageQuestionShows(:final question) => ColoredBox(
                  key: ValueKey(shows),
                  color: palette.page,
                  child: _PageQuestion(
                    page: page,
                    id: question,
                    active: active,
                  ),
                ),
                _ => _MarginCards(
                  key: const ValueKey(PageList),
                  page: page,
                  shows: shows,
                  active: active,
                  places: places,
                  showingNotes: showingNotes,
                  showingQuestions: showingQuestions,
                  pageWidth: pageWidth,
                  cards: cards,
                  onShowVersion: onShowVersion,
                  composer: composer,
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// How far down a page is, [y], and how tall, [height], in its own pixels,
/// in a window [viewport] big, as it last told (L95).
@immutable
class PageScroll {
  const PageScroll({this.y = 0, this.height = 0, this.viewport = Size.zero});

  final double y;
  final double height;
  final Size viewport;

  @override
  bool operator ==(Object other) =>
      other is PageScroll &&
      other.y == y &&
      other.height == height &&
      other.viewport == viewport;

  @override
  int get hashCode => Object.hash(y, height, viewport);
}

/// The page's margin, [child], with the page's one scrollbar at its end
/// (L95): the app's own, as the chat's thread draws it, as long as the
/// page is tall and as far down as [scroll] tells, which a drag on its
/// thumb scrolls the page to ([onScrollTo]), in the page's pixels, the
/// page laid out [pageWidth] wide in the window's points. The wheel, or a
/// touchpad, over the margin scrolls the page itself ([onScrollDown]) once
/// what is under the pointer can't scroll that way, as a card's thread or
/// a question's.
class _PageScroll extends StatefulWidget {
  const _PageScroll({
    required this.scroll,
    required this.pageWidth,
    required this.onScrollTo,
    required this.onScrollDown,
    required this.child,
  });

  final ValueListenable<PageScroll> scroll;
  final double pageWidth;
  final ValueChanged<double> onScrollTo;
  final void Function(double by, {required bool glides}) onScrollDown;
  final Widget child;

  @override
  State<_PageScroll> createState() => _PageScrollState();
}

class _PageScrollState extends State<_PageScroll> {
  late final _bar = _BarScroll(onWheel: _wheel);

  /// Whether the bar is being brought to where the page told it is, which
  /// scrolls the page nowhere.
  bool _following = false;

  @override
  void initState() {
    super.initState();
    widget.scroll.addListener(_told);
    _bar.addListener(_moved);
  }

  @override
  void didUpdateWidget(_PageScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scroll != widget.scroll) {
      oldWidget.scroll.removeListener(_told);
      widget.scroll.addListener(_told);
    }
    if (oldWidget.pageWidth != widget.pageWidth) _followSoon();
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_told);
    _bar.dispose();
    super.dispose();
  }

  /// The window's points a page's pixel.
  double get _scale {
    final width = widget.scroll.value.viewport.width;
    return width > 0 ? widget.pageWidth / width : 1;
  }

  void _told() {
    if (!mounted) return;
    setState(() {});
    _followSoon();
  }

  /// Brings the bar to where the page is, once it is laid out as tall.
  void _followSoon() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow());

  void _follow() {
    if (!mounted || !_bar.hasClients) return;
    final position = _bar.position;
    // Not while its thumb is held.
    if (position.isScrollingNotifier.value) return;
    final to = clampDouble(
      widget.scroll.value.y * _scale,
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (to == position.pixels) return;
    _following = true;
    position.jumpTo(to);
    _following = false;
  }

  void _moved() {
    if (_following || !_bar.hasClients) return;
    widget.onScrollTo(_bar.position.pixels / _scale);
  }

  /// A wheel's turn [by] the window's points down, as Flutter's embedder
  /// makes it of a notch: Windows' lines a notch times a hundred thirds of
  /// a pixel, then the window's pixels a point. Over the page, WebView2
  /// scrolls a notch as many of the page's pixels as Edge does, which is
  /// as many as those pixels of the window (the Windows fork's FORK.md, 3),
  /// so that the margin's notch goes as far as the page's.
  void _wheel(double by) =>
      widget.onScrollDown(by * View.of(context).devicePixelRatio, glides: true);

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    // After what is under the pointer, which hears it first, and takes it
    // while it can scroll that way.
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (event) => _wheel((event as PointerScrollEvent).scrollDelta.dy),
    );
  }

  /// A touchpad's fingers moving over the margin: the page follows them,
  /// as it does under them.
  void _pan(PointerPanZoomUpdateEvent event) {
    final moved = event.localPanDelta.dy;
    if (moved == 0) return;
    widget.onScrollDown(-moved / _scale, glides: false);
  }

  @override
  Widget build(BuildContext context) {
    final scroll = widget.scroll.value;
    return Listener(
      onPointerSignal: _signal,
      onPointerPanZoomUpdate: _pan,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            width: _reach,
            child: ScrollConfiguration(
              // Its one bar is the one below, on every platform.
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false, overscroll: false),
              child: RawScrollbar(
                controller: _bar,
                child: SingleChildScrollView(
                  controller: _bar,
                  physics: const ClampingScrollPhysics(),
                  child: SizedBox(
                    width: _reach,
                    height: scroll.height * _scale,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// How wide the bar's room is at the margin's end: as wide as the app's
  /// bars are drawn, inside the cards' own inset.
  static const _reach = 6.0;
}

/// The scrollbar's scroll beside the margin, whose wheel scrolls the page
/// ([onWheel]) rather than itself: the bar follows as the page tells
/// where it went.
class _BarScroll extends ScrollController {
  _BarScroll({required this.onWheel});

  final ValueChanged<double> onWheel;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _BarPosition(
    onWheel: onWheel,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

class _BarPosition extends ScrollPositionWithSingleContext {
  _BarPosition({
    required this.onWheel,
    required super.physics,
    required super.context,
    super.oldPosition,
    super.debugLabel,
  }) : super(keepScrollOffset: false);

  final ValueChanged<double> onWheel;

  @override
  void pointerScroll(double delta) => onWheel(delta);
}

/// The margin's cards (design page 9, *At rest*, How it behaves 1 to 3):
/// each open question and note whose element shows at the page's state, a
/// card level with it, pushed down past the one above rather than over it,
/// moving with the page as it scrolls; the focused note's, kept at the top
/// while its element doesn't show; and a new note's card, level with what
/// you clicked. One card shows whole at a time: the focused one, else the
/// newest open note's, while no new note is being written. A click on the
/// margin around them lets the focused one go. With none, it says how to
/// pin a note.
class _MarginCards extends ConsumerStatefulWidget {
  const _MarginCards({
    super.key,
    required this.page,
    required this.shows,
    required this.active,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.cards,
    required this.onShowVersion,
    this.composer,
  });

  final PageId page;
  final PageShows shows;

  /// Whether the pane shows: only then are the replies of the card that
  /// shows whole read.
  final bool active;

  final ValueListenable<PagePlaces?> places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;
  final double pageWidth;
  final ValueNotifier<Map<String, Rect>> cards;
  final VoidCallback onShowVersion;
  final ({double top, Widget child})? composer;

  @override
  ConsumerState<_MarginCards> createState() => _MarginCardsState();
}

class _MarginCardsState extends ConsumerState<_MarginCards> {
  /// The notes carded as it last built.
  var _carded = const <PageNote>[];

  /// Each note deleted since its card showed (S81), by its id: its card as
  /// it was, whole or not, folding away at the top it stood at.
  final _leaving = <String, ({PageNote note, bool whole, double top})>{};
  String? _whole;

  @override
  Widget build(BuildContext context) {
    final _MarginCards(
      :page,
      :shows,
      :active,
      :places,
      :showingNotes,
      :showingQuestions,
      :pageWidth,
      :cards,
      :onShowVersion,
    ) = widget;
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final view = ref.watch(pageViewProvider(page)).value;
    final reading = ref.watch(pageReadingProvider(page));
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final written = view?.notes ?? const <PageNote>[];
    final focused = switch (shows) {
      PageNoteShows(:final note) => note,
      _ => null,
    };
    final notes = [
      for (final note in notesInPageOrder(written, reading))
        if (note.id == focused || (note.open && showingNotes.contains(note.id)))
          note,
    ];
    final questions = [
      for (final question in questionsInPageOrder(
        ref.watch(pageQuestionsProvider(page)),
        reading,
      ))
        if (showingQuestions.contains('${question.id.value}')) question,
    ];
    final carded = {for (final note in notes) note.id};
    String? newest;
    for (final note in written) {
      if (note.open && carded.contains(note.id)) newest = note.id;
    }
    final composer = widget.composer;
    final whole = composer != null
        ? null
        : focused != null && carded.contains(focused)
        ? focused
        : newest;
    // A card whose note is gone from the thread, deleted, folds away where
    // it stood.
    if (view != null) {
      final kept = {for (final note in written) note.id};
      for (final note in _carded) {
        if (kept.contains(note.id) || _leaving.containsKey(note.id)) continue;
        _leaving[note.id] = (
          note: note,
          whole: note.id == _whole,
          top: cards.value['$_noteKey${note.id}']?.top ?? 0,
        );
      }
      _carded = notes;
      _whole = whole;
    }
    final leaving = {
      for (final MapEntry(:key, :value) in _leaving.entries)
        if (!carded.contains(key)) key: value,
    };
    final keys = [
      for (final question in questions) '$_questionKey${question.id.value}',
      for (final note in notes) '$_noteKey${note.id}',
      for (final id in leaving.keys) '$_noteKey$id',
      if (composer != null) _composerKey,
    ];
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focused == null
                ? null
                : () => panel.focusOnPage(const PageList()),
          ),
          if (keys.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(
                'Turn Note on and click anything on the page to pin a note '
                'to it, or Ctrl+click it.',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: 1.4,
                  color: palette.ink3,
                ),
              ),
            ),
          CustomMultiChildLayout(
            delegate: _MarginLayout(
              places: places,
              pageWidth: pageWidth,
              keys: keys,
              pinned: {
                for (final note in notes)
                  if (!showingNotes.contains(note.id)) '$_noteKey${note.id}',
              },
              composerTop: composer?.top,
              held: {
                for (final MapEntry(:key, :value) in leaving.entries)
                  '$_noteKey$key': value.top,
              },
              cards: cards,
            ),
            children: [
              for (final question in questions)
                LayoutId(
                  id: '$_questionKey${question.id.value}',
                  child: switch (pageStandsOf(
                    question,
                    ref.watch(agentNameProvider(question.chat)),
                  )) {
                    (:final stands, :final after) => _QuestionCard(
                      question: question,
                      text: listed[question.id] ?? question.topicLabel,
                      stands: stands,
                      on: [
                        onLineOf(
                          reading.questionsOn[question.id],
                          reading.nameOf(question.pageAt ?? ''),
                        ),
                        ?after,
                      ].where((part) => part.isNotEmpty).join(' · '),
                      onOpen: () =>
                          panel.showOnPage(PageQuestionShows(question.id)),
                    ),
                  },
                ),
              for (final note in notes)
                LayoutId(
                  id: '$_noteKey${note.id}',
                  child: _Grow(
                    open: true,
                    grows: false,
                    onGone: () {},
                    child: _NoteCard(
                      page: page,
                      note: note,
                      whole: note.id == whole,
                      active: active,
                      focused: composer == null && note.id == focused,
                      onFocus: () {
                        if (note.id != focused) {
                          panel.focusOnPage(PageNoteShows(note.id));
                        }
                      },
                      onShowVersion: onShowVersion,
                    ),
                  ),
                ),
              for (final MapEntry(key: id, value: left) in leaving.entries)
                LayoutId(
                  id: '$_noteKey$id',
                  child: _Grow(
                    open: false,
                    grows: false,
                    onGone: () {
                      if (mounted) setState(() => _leaving.remove(id));
                    },
                    child: _NoteCard(
                      page: page,
                      note: left.note,
                      whole: left.whole,
                      active: false,
                      focused: false,
                      onFocus: () {},
                      onShowVersion: onShowVersion,
                    ),
                  ),
                ),
              if (composer != null)
                LayoutId(id: _composerKey, child: composer.child),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lays the margin's cards out by [keys], each level with its element as
/// [places] has it, the page laid out [pageWidth] wide; a card [pinned] at
/// the top; the new note's at [composerTop]: in the order they stand, each
/// pushed down past the one above, [cards] told where each went.
class _MarginLayout extends MultiChildLayoutDelegate {
  _MarginLayout({
    required this.places,
    required this.pageWidth,
    required this.keys,
    required this.pinned,
    required this.composerTop,
    required this.cards,
    this.held = const {},
  }) : super(relayout: places);

  final ValueListenable<PagePlaces?> places;
  final double pageWidth;
  final List<String> keys;
  final Set<String> pinned;
  final double? composerTop;
  final ValueNotifier<Map<String, Rect>> cards;

  /// The cards that fold away, each at the top it stood at, by its key.
  final Map<String, double> held;

  /// How far in from the margin's sides the cards stand (page 9's `.card`),
  /// and apart.
  static const _side = 14.0;
  static const _gap = 8.0;

  @override
  void performLayout(Size size) {
    final placed = places.value;
    final scale = placed != null && placed.viewport.width > 0
        ? pageWidth / placed.viewport.width
        : 1.0;
    double levelOf(String key) {
      if (held[key] case final top?) return top;
      if (key == _composerKey) return composerTop ?? _side;
      if (pinned.contains(key)) return _side;
      final rect = key.startsWith(_questionKey)
          ? placed?.questions[key.substring(_questionKey.length)]
          : placed?.notes[key.substring(_noteKey.length)];
      return rect == null ? _side : rect.top * scale;
    }

    final order = [for (final (index, key) in keys.indexed) (index, key)]
      ..sort((a, b) {
        final byLevel = levelOf(a.$2).compareTo(levelOf(b.$2));
        return byLevel != 0 ? byLevel : a.$1.compareTo(b.$1);
      });
    final width = math.max(0.0, size.width - 2 * _side);
    final laid = <String, Rect>{};
    var floor = double.negativeInfinity;
    for (final (_, key) in order) {
      if (!hasChild(key)) continue;
      final card = layoutChild(
        key,
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: math.max(0, size.height - 2 * _side),
        ),
      );
      // A card that folds away holds the top it stood at, whatever the
      // cards above it do meanwhile, and those below stand clear of both.
      final held = this.held.containsKey(key);
      final top = held ? levelOf(key) : math.max(levelOf(key), floor);
      positionChild(key, Offset(_side, top));
      laid[key] = Offset(_side, top) & card;
      floor = math.max(floor, top + card.height + _gap);
    }
    // Read as the line paints, after this layout.
    if (!mapEquals(laid, cards.value)) cards.value = laid;
  }

  @override
  bool shouldRelayout(_MarginLayout oldDelegate) =>
      oldDelegate.places != places ||
      oldDelegate.pageWidth != pageWidth ||
      !listEquals(oldDelegate.keys, keys) ||
      !setEquals(oldDelegate.pinned, pinned) ||
      oldDelegate.composerTop != composerTop ||
      !mapEquals(oldDelegate.held, held) ||
      oldDelegate.cards != cards;
}

/// A card's ground in the margin (page 9's `.card`): the page's, in its
/// line; focused, in the stronger line and raised (`.card.focus`), the one
/// fading into the other.
class _CardGround extends StatelessWidget {
  const _CardGround({required this.focused, required this.child});

  final bool focused;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: focused,
      builder: (context, t, child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: PixelBorder.allOf(
            context,
            color: Color.lerp(palette.line, palette.line2, t)!,
          ),
          boxShadow: BoxShadow.lerpList(const [], palette.shadow2, t),
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// A note's card in the margin (design page 9's `.card`): folded, the first
/// line of your note and its replies, or Waits while your words in it wait
/// for Send notes ([standsOf]), a dot before them while one is a reply you
/// haven't read; whole, its thread: what it's on at which state,
/// your words, the agent's replies, a dot before each you hadn't read as it
/// came whole, each version that answered it, and a field to answer.
/// Showing whole, its replies are read. Focused, it stands out; a click
/// anywhere on it focuses it. Folding and opening, it glides to its new
/// height as what it shows cross-fades.
class _NoteCard extends HookConsumerWidget {
  const _NoteCard({
    required this.page,
    required this.note,
    required this.whole,
    required this.active,
    required this.focused,
    required this.onFocus,
    required this.onShowVersion,
  });

  final PageId page;
  final PageNote note;
  final bool whole;

  /// Whether the pane shows: only then are its replies read.
  final bool active;

  final bool focused;
  final VoidCallback onFocus;
  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final reading = ref.watch(pageReadingProvider(page));
    final faded = !note.open || reading.gone(note.id);
    final replies = standsOf(note, ref.watch(agentPageProvider(page)));
    final unread = _useReplies(ref, page, note, shows: whole, active: active);
    final Widget shown = whole
        ? Column(
            key: const ValueKey('whole'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                // At its foot, it follows what comes in (L69).
                child: FollowsFoot(
                  entries: note.thread.length,
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                  child: _CardThread(
                    page: page,
                    note: note,
                    unread: unread,
                    onShowVersion: onShowVersion,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
                child: _NoteField(page: page, note: note.id, open: note.open),
              ),
            ],
          )
        : Padding(
            key: const ValueKey('folded'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    note.words.split('\n').first,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      height: 1.45,
                      color: faded ? palette.ink3 : palette.ink,
                    ),
                  ),
                ),
                if (replies.isNotEmpty)
                  _Replies(
                    replies,
                    unread: note.unread,
                    style: TextStyle(
                      fontSize: FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          );
    final content = AnimatedSwitcher(
      duration: motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topLeft,
        children: [
          for (final each in previous)
            Positioned(left: 0, top: 0, right: 0, child: each),
          ?current,
        ],
      ),
      child: shown,
    );
    return Semantics(
      container: true,
      label: 'Your note on ${elementTitleOf(note.text, note.path)}',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => onFocus(),
        child: MouseRegion(
          cursor: whole ? MouseCursor.defer : SystemMouseCursors.click,
          child: _CardGround(
            focused: focused,
            // Reduced motion folds it at once: an AnimatedSize given no
            // time lays itself out again as it lays out.
            child: motion.medium == Duration.zero
                ? content
                : AnimatedSize(
                    duration: motion.medium,
                    curve: Motion.curve,
                    alignment: Alignment.topCenter,
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}

/// A note's thread in its card (design page 9, *A thread focused*, How it
/// behaves 2): what it's on at which state, and when; your note and what
/// you wrote since, each dimmed while it waits for Send notes, saying so,
/// with Delete ([WaitingToSend]; S81), a write deleted folding away; its
/// agent's replies, each with its face, its name and
/// when, and a dot before each [unread] names; and each version that
/// answered it, and what resolved it.
class _CardThread extends HookConsumerWidget {
  const _CardThread({
    required this.page,
    required this.note,
    required this.unread,
    required this.onShowVersion,
  });

  final PageId page;
  final PageNote note;

  /// The replies a dot marks, as ones you hadn't read as it came whole.
  final Set<String> unread;

  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final row = ref.watch(agentPageProvider(page));
    final reading = ref.watch(pageReadingProvider(page));
    final entries = note.thread;
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final entry in entries) {
        final next = stampLabelChanges(entry.at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == row?.chat).firstOrNull,
      ),
    );
    final latest = row?.latestVersion;
    final yours = TextStyle(fontSize: 13, height: 1.5, color: palette.ink);
    // What comes in opens in at its end, as in the chat's thread
    // (motion.md, *The thread*; L69).
    return GlideColumn(
      gap: 8,
      children: [
        CardOn(
          key: const ValueKey('on'),
          element: elementTitleOf(note.text, note.path),
          rest: [
            if (reading.gone(note.id)) 'Gone' else reading.nameOf(note.address),
            stampLabel(note.first.at, now),
          ].join(' · '),
        ),
        // Each by its own, so that a write deleted leaves alone.
        for (final entry in entries)
          KeyedSubtree(
            key: ValueKey((entry.kind, entry.id, entry.at)),
            child: switch (entry.kind) {
              // Waiting for Send notes, dimmed, saying so, with Delete
              // (S81).
              PageEntryKind.note || PageEntryKind.write => WaitingToSend(
                waits: row?.waits(entryNumberOf(entry.id)) ?? false,
                onDelete: () => unawaited(_deleteIn(ref, page, entry.id)),
                child: DefaultTextStyle.merge(
                  style: yours,
                  child: MessageText(entry.words ?? ''),
                ),
              ),
              PageEntryKind.reply => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: switch (chat) {
                      final chat? => Avatar(
                        seed: chat.avatarSeed,
                        colors: AvatarPalettes.of(chat.palette),
                        size: 16,
                        ring: palette.page,
                      ),
                      null => const SizedBox.square(dimension: 16),
                    },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          '${chat?.memberName ?? 'coordinator'} · '
                          '${stampLabel(entry.at, now)}',
                          style: TextStyle(
                            fontSize: FontSizes.xs,
                            color: palette.ink3,
                          ),
                        ),
                        DefaultTextStyle.merge(
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: palette.ink2,
                          ),
                          child: UnreadLead(
                            unread: unread.contains(entry.id),
                            child: DecisionText(entry.words ?? ''),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              PageEntryKind.resolve => const InfoLineRow(
                glyph: Glyphs.check,
                what: 'Resolved',
              ),
              // Your reads join no thread, and its view's keeps no
              // delete and no send ([AgentPageView.gained]).
              PageEntryKind.read ||
              PageEntryKind.delete ||
              PageEntryKind.send => const SizedBox.shrink(),
              PageEntryKind.version => _VersionEntry(
                page: page,
                entry: entry,
                latest: entry.version == latest,
                onShow: () {
                  final opened = _firstOpened(ref, row, entry);
                  if (opened != null) {
                    panel.showOnPage(PageQuestionShows(opened));
                  } else {
                    onShowVersion();
                  }
                },
              ),
            },
          ),
      ],
    );
  }
}

/// A new note's card in the margin, focused, level with what you clicked
/// (design page 9, *A new note*), or, not [boxed], the new note on the
/// sheet itself, on the phone, its field the one box (L55): what it's on
/// at which state, and the field, with Send; what the note goes to, when it
/// goes to a question, and why the last didn't go, when it didn't. Enter
/// sends on the desktop, as the decision's field does, and Escape closes it.
class _NewNoteCard extends StatelessWidget {
  const _NewNoteCard({
    super.key,
    required this.page,
    required this.click,
    required this.name,
    required this.onQuestion,
    required this.focus,
    required this.refusal,
    required this.ready,
    required this.onSend,
    required this.onNotSent,
    required this.onClose,
    this.boxed = true,
  });

  /// The page it notes on, whose new note its box keeps.
  final PageId page;

  final PageNoteClick click;

  /// The name of the state it notes at.
  final String name;

  /// The question its note goes to, its element holding the one clicked.
  final Decision? onQuestion;

  final FocusNode focus;
  final String? refusal;

  /// Whether what it holds can go now.
  final bool Function() ready;

  /// Sends the note's words, throwing what didn't go.
  final Future<void> Function(String words) onSend;

  /// Says why the last didn't go.
  final void Function(String reason) onNotSent;

  final VoidCallback onClose;

  /// Whether it is a card, in the margin, rather than on the sheet.
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final question = onQuestion;
    final meta = switch (refusal) {
      final reason? => 'Not sent: $reason',
      null when question != null => 'To ${question.codeLabel}, as a note on it',
      null => null,
    };
    final note = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        CardOn(element: elementTitleOf(click.text, click.path), rest: name),
        // The one message box (A70), its words kept for the page.
        MessageBox(
          draft: newNoteDraft(page),
          look: BoxLook.card,
          takesImages: false,
          send: BoxSend.whileWritten,
          growsUp: false,
          focus: focus,
          hint: 'Write a note',
          ready: ready,
          onSend: (words, _) => onSend(words),
          onNotSent: onNotSent,
        ),
        if (meta != null)
          Text(
            meta,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.xs,
              height: 1.35,
              color: palette.ink3,
            ),
          ),
      ],
    );
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Semantics(
        container: true,
        label: 'A new note',
        child: boxed
            ? _CardGround(
                focused: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  child: note,
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(
                  _onSheetSide,
                  _onSheetTop,
                  _onSheetSide,
                  0,
                ),
                child: note,
              ),
      ),
    );
  }
}

/// A question's card in the margin (design page 9's `.card.q`): its code
/// and its question, where it stands, and what it's on at which state; a
/// click opens it in the margin, as the list does.
class _QuestionCard extends HookWidget {
  const _QuestionCard({
    required this.question,
    required this.text,
    required this.stands,
    required this.on,
    required this.onOpen,
  });

  final Decision question;
  final String text;

  /// Where it stands, beside its title ([pageStandsOf]).
  final String stands;
  final String on;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final card = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: StateFade(
          on: hovered.value,
          builder: (context, t, child) => Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: Color.lerp(palette.page, palette.hover, t),
              borderRadius: BorderRadius.circular(Radii.card),
              border: PixelBorder.allOf(context, color: palette.line),
            ),
            child: child,
          ),
          child: DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    // Muted once it waits on its agent (round 2's `.ico.dim`).
                    Glyph(
                      Glyphs.decide,
                      size: 13,
                      color: question.onAgent ? palette.ink3 : palette.accent,
                    ),
                    Expanded(
                      child: Text(
                        '${question.codeLabel} · $text',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    Text(stands, style: small),
                  ],
                ),
                Text(on, style: small),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: question.codeLabel,
      child: card,
    );
  }
}

/// The light line a focused card draws to its element on the page, only
/// while it is focused (design page 9, *A thread focused*, How it behaves
/// 1): from the card's edge at its first line to just past the ring on its
/// element, curving there, as the margin lays the card out and as the page
/// tells where the element is. On the phone, it rises from the [sheet]'s thread
/// instead, at its first line by the sheet's edge, to the ring above the
/// sheet (design page 9, *A thread*; L55). It fades in and out; focusing
/// another card glides it to that card's element over motion.md's medium
/// time, rather than one going as the other comes. [card] is the focused
/// card's key among [cards], or the sheet's thread's, or null for none;
/// its element is its note's, as [places] has it, or [element], in the
/// page's room, for a new note's. The page is laid out [pageWidth] wide,
/// and the margin starts [marginLeft] in.
class PageThreadLine extends StatefulWidget {
  const PageThreadLine({
    super.key,
    required this.card,
    required this.cards,
    required this.places,
    required this.element,
    required this.pageWidth,
    required this.marginLeft,
    this.sheet,
    this.moving,
  });

  final String? card;
  final ValueListenable<Map<String, Rect>> cards;
  final ValueListenable<PagePlaces?> places;
  final Rect? element;
  final double pageWidth;
  final double marginLeft;

  /// On the phone, where the sheet stands now, in the line's room, as [moving]
  /// tells it moves; null with the margin.
  final Rect? Function()? sheet;
  final Listenable? moving;

  @override
  State<PageThreadLine> createState() => _PageThreadLineState();
}

/// Where a line goes from and to, and whether it rises from the sheet.
typedef _Ends = ({Offset from, Offset to, bool rising});

class _PageThreadLineState extends State<PageThreadLine>
    with TickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    value: widget.card == null ? 0 : 1,
  );
  late final AnimationController _glide = AnimationController(
    vsync: this,
    value: 1,
  );
  late final CurvedAnimation _gliding = Motion.curved(_glide);

  /// The card it goes from, kept as it fades out, and where it went from
  /// and to as focus moved on to it, which it glides from.
  late String? _shown = widget.card;
  _Ends? _was;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _fade.duration = motion.short;
    _glide.duration = motion.medium;
  }

  @override
  void didUpdateWidget(PageThreadLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final card = widget.card;
    if (card == oldWidget.card) return;
    if (card == null) {
      unawaited(_fade.reverse());
      return;
    }
    // From where it stands now, as the old one laid it out.
    _was = oldWidget.card == null ? null : _endsNow(oldWidget);
    _shown = card;
    if (_was != null) unawaited(_glide.forward(from: 0));
    unawaited(_fade.forward());
  }

  @override
  void dispose() {
    _gliding.dispose();
    _glide.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// Where the line stands now, laid out as [line] has it, gliding from
  /// where it was.
  _Ends? _endsNow(PageThreadLine line) {
    final card = _shown;
    if (card == null) return null;
    final target = _endsOf(card, line);
    final was = _was;
    if (target == null || was == null || _glide.isCompleted) return target;
    final t = _gliding.value;
    return (
      from: Offset.lerp(was.from, target.from, t)!,
      to: Offset.lerp(was.to, target.to, t)!,
      rising: target.rising,
    );
  }

  /// How far down a card its first line stands, how far past its
  /// element's sides the ring stands, and how far under it, in the page's
  /// pixels (the script's ring).
  static const _firstLine = 16.0;
  static const _ring = 6.0;
  static const _ringFoot = 4.0;

  /// The room a line rising from the sheet keeps to turn to the ring
  /// beside it, rather than rise to its foot.
  static const _turn = 12.0;

  /// Where the line for [card] goes, as [line] lays it out: null while the
  /// card or its element isn't laid out, or the element reaches the card,
  /// or, on the phone, stands under the sheet.
  static _Ends? _endsOf(String card, PageThreadLine line) {
    final placed = line.places.value;
    final scale = placed != null && placed.viewport.width > 0
        ? line.pageWidth / placed.viewport.width
        : 1.0;
    Rect? to;
    if (card == _composerKey) {
      to = line.element;
    } else if (card.startsWith(_noteKey)) {
      final rect = placed?.notes[card.substring(_noteKey.length)];
      if (rect != null) {
        to = Rect.fromLTRB(
          rect.left * scale,
          rect.top * scale,
          rect.right * scale,
          rect.bottom * scale,
        );
      }
    }
    if (to == null) return null;
    final level = to.top + math.min(to.height, 2 * _firstLine) / 2;
    if (line.sheet case final sheetOf?) {
      final sheet = sheetOf();
      if (sheet == null) return null;
      final start = Offset(
        sheet.right - _sheetInsets.right,
        sheet.top + _sheetFirstLine,
      );
      // Beside the ring, or, where the ring reaches the line's side, at
      // its foot.
      final beside = to.right + _ring * scale;
      final end = beside < start.dx - _turn
          ? Offset(beside, level)
          : Offset(start.dx, to.bottom + _ringFoot * scale);
      if (end.dy >= sheet.top) return null;
      return (from: start, to: end, rising: true);
    }
    final from = line.cards.value[card];
    if (from == null) return null;
    final start = Offset(line.marginLeft + from.left, from.top + _firstLine);
    final end = Offset(
      math.min(to.right + _ring * scale, line.marginLeft - 1),
      level,
    );
    if (end.dx >= start.dx) return null;
    return (from: start, to: end, rising: false);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _LinePainter(
      ends: () => _endsNow(widget),
      shown: _fade,
      repaint: Listenable.merge([
        widget.cards,
        widget.places,
        _fade,
        _glide,
        ?widget.moving,
      ]),
      color: Palette.of(context).line2,
    ),
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.ends,
    required this.shown,
    required Listenable repaint,
    required this.color,
  }) : super(repaint: repaint);

  final _Ends? Function() ends;
  final Animation<double> shown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = shown.value;
    final line = ends();
    if (opacity <= 0 || line == null) return;
    final (:from, :to, :rising) = line;
    final path = Path()..moveTo(from.dx, from.dy);
    if (rising) {
      // Up from the sheet, then level into the ring beside it, as page 9's
      // path curves; or straight up to its foot.
      final rise = from.dy - to.dy;
      final level = to.dx < from.dx;
      path.cubicTo(
        from.dx,
        from.dy - rise / 2,
        level ? from.dx : to.dx,
        level ? to.dy : to.dy + rise / 2,
        to.dx,
        to.dy,
      );
    } else {
      // Level at both ends, as page 9's path curves from the card to the
      // element.
      final across = from.dx - to.dx;
      path.cubicTo(
        from.dx - across / 3,
        from.dy,
        to.dx + across / 3,
        to.dy,
        to.dx,
        to.dy,
      );
    }
    final ink = color.withValues(alpha: color.a * opacity);
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      )
      ..drawCircle(to, 2, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) => true;
}
