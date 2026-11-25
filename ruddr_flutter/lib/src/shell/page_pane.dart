import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart'
    show ValueListenable, clampDouble, mapEquals, setEquals;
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
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import '../backend/backend.dart';
import '../model/chat.dart' show Member;
import '../model/decision.dart';
import '../model/page.dart';
import '../model/page_changes.dart';
import '../model/review.dart';
import '../model/state.dart' show UnitStatus;
import '../model/thread.dart' show Bubble, YourImage, YourMessage;
import '../phone/app_bar.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/count_pill.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/line_box.dart';
import '../widgets/popover.dart'
    show
        SheetFade,
        SheetGrab,
        SheetMoves,
        SheetPulls,
        SheetRests,
        SheetScroll,
        SheetSizes,
        SheetSwipe,
        SheetTitle;
import '../widgets/quiet_scrollbar.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unread_dot.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/window_shots.dart';
import '../widgets/zoom.dart';
import 'composer.dart' show BoxLook, BoxSend, MessageBox;
import 'composer_images.dart' show keptImagesOf;
import 'on_its_way.dart' show WaitsFor, readingOf, waitOf;
import 'decision_seen.dart';
import 'decision_thread.dart';
import 'decision_text.dart';
import 'decision_view.dart';
import 'decisions_state.dart';
import 'info_run.dart';
import 'margin.dart';
import 'mentions.dart';
import 'message_text.dart';
import 'open_item.dart';
import 'page_views.dart';
import 'page_web.dart';
import 'pages_state.dart';
import 'queue_link.dart';
import 'review_state.dart';
import 'side_panel.dart';
import 'side_widths.dart';
import 'thread_landing.dart';
import 'thread_view.dart' show BubbleLook, BubbleView;
import 'time.dart';
import 'warm_chat.dart';
import 'window_keys.dart' show windowKey, windowKeysWork;
import 'window_bar.dart';
import 'window_frame.dart';
import '../widgets/unselected.dart';
import 'read_selection.dart';
import '../widgets/primary_key.dart';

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
/// Back puts the sheet away first. Nothing outlines what changed. Should
/// Android end its view's renderer, it opens again from the server's copy
/// where it stood (A93).
///
/// Back in a chat the window keeps, its page shows as you left it, its view
/// kept while you were away ([PageViews]; L192). Anywhere else a page that
/// opens down from its top, as Reopen hands it over or a new version came
/// meanwhile, shows the panel's well until it stands where you left it,
/// never its top first.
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
    this.owner,
  });

  /// What its panel belongs to ([panelOwnerProvider]): its view is kept as
  /// a chat's while the chat is away (L192).
  final Object? owner;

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

  /// Back to Pages, in its bar's first place, from any depth (L115): the
  /// page goes, its margin and what it holds with it, for the chat's pages,
  /// the list it was picked from, or, in a chat's panel, that chat's,
  /// however it opened (L60), or, in a project view's, the list of the chat
  /// it belongs to (L62); null for none, its bar having the page's icon
  /// there. Escape goes up one level at a time instead (A79).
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
  /// The page's surface, and what the pane hears of it: another once its
  /// view's renderer went, as Android ends it (A93).
  late PageSurface _surface;
  late StreamSubscription<PageEvent> _heard;
  late StreamSubscription<void> _goneHeard;
  late final PageSpots _spots;

  /// Where its view comes from, kept or new, and goes (L192).
  late final PageViews _views;

  /// Whether its view was kept as another pane left it, until the page's
  /// first view comes, which may be a version newer than it shows.
  var _kept = false;

  /// What the window drew of the page as the pane before left it, drawn in
  /// the page's place until its kept view paints again (L195).
  WindowShot? _shot;

  /// What the window drew of the page as its chat went, for its view to be
  /// kept with.
  WindowShot? _leaving;

  /// Where the page's view stands, for what the window drew of it.
  final _viewPlace = GlobalKey();

  /// Whether it has built once, after which a change of what it shows
  /// builds again.
  var _built = false;

  /// Whether it tells [_spots] where the page stands: once it shows, not
  /// while it warms out of sight (A65).
  var _told = false;

  /// The version the page shows, once loaded, and the one loading.
  int? _shown;
  int? _loading;

  /// Where it opens, as it was handed over ([PagePane.spot]).
  PageSpot? _handed;

  /// Whether the panel's well stands in the page's place: while a page
  /// handed over as far down loads and goes there, so that the first frame
  /// it shows in shows it where you left it, never its top first (L192).
  bool _covered = false;

  /// Where the page is, as it last told.
  String _address = '';

  /// How far down the page is, as it last told as it scrolled, or as far
  /// as it was last taken.
  double _y = 0;

  /// The [PagePane.goes] it went for last.
  int _wentFor = -1;

  /// The state of the page an option of the question it shows is drawn in,
  /// once a pick of the option took the page there (asks/p1 A), while the
  /// page stands there: the question's ring and line came in for a moment,
  /// then went, and stay gone (asks/p1 n3). Null while the question stands
  /// as a focused card, its element ringed as a focused note's is.
  String? _optionAt;

  /// Where the page goes next for an option picked, once its layer is put.
  String? _toOption;

  /// What ends the moment the ring and the line stand in [_optionAt]: they
  /// come in at motion.md's short time, hold [Motion.holdFor], then go out
  /// at its short time; null once it ended.
  Timer? _optionRings;

  /// Whether the question it shows has its ring and its line: as a focused
  /// card, or for a moment in an option's state.
  bool get _questionRings => _optionAt == null || _optionRings != null;

  /// How many moments the picks took the page to an option's state for:
  /// each new one brings the ring and the line in anew, from nothing,
  /// whatever stood there before.
  int _moments = 0;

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

  /// Leaves [EscapeOrder], which it joins while the phone's sheet is up
  /// ([_orderEscape]); null while it isn't in it.
  VoidCallback? _leaveEscapes;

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

  /// Where the margin last laid its cards out, by their keys, and the one
  /// the pointer rests on, null for none.
  final _cards = ValueNotifier<Map<String, Rect>>(const {});
  final _rested = ValueNotifier<String?>(null);

  /// How far down the page is and how tall, in its own pixels, as it last
  /// told, for the scrollbar beside its margin (L95).
  final _scroll = ValueNotifier<PageScroll>(const PageScroll());

  /// How far in the margin stands beside the page as its threads come and
  /// go, docked and given the window (L95, A78): it slides in from the
  /// panel's end over the page's end, which gave it its width (motion.md,
  /// *The page's margin*).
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

  /// Whether, on the phone, the sheet is up, with the page's questions and
  /// threads, or the one picked to show: once Threads brings it, or a note
  /// or a question is picked to show, or as it was handed over. Beside the
  /// margin, nothing lies over the page (A78).
  /// How tall the page's room under its head was as it last laid out.
  double _pageRoom = 0;

  late bool _listOpen =
      _sheeted && (_handed?.listOpen ?? widget.shows is! PageList);

  /// Whether the threads come up in the sheet, as on the phone (L55), with
  /// no room for the margin.
  bool get _sheeted =>
      !widget.expanded && FormFactor.of(context) == FormFactor.phone;

  /// Whether the margin stands beside the page, docked or given the
  /// window, while its threads do: from Threads, a thread or a question
  /// picked to show, or a new note, until Threads again or Escape (L57,
  /// A78); never in the sheet.
  bool get _margin => !_sheeted && widget.threads;

  @override
  void initState() {
    super.initState();
    // Handed over where it stood, it opens there, not at what it shows.
    _handed = widget.spot;
    if (_handed != null) _wentFor = widget.goes;
    _covered = _downIn(_handed);
    _views = ref.read(pageViewsProvider);
    _makeSurface();
    // It tells where the page stands once it shows, not while it warms
    // out of sight (A65), below.
    _spots = ref.read(pageSpotsProvider);
    HardwareKeyboard.instance.addHandler(_key);
    ref.listenManual(pageViewProvider(widget.page), (last, next) {
      if (next.value case final view?) {
        // A version that came while its view was kept loads where you
        // were under the well, as one that opens down the page does. What
        // the page showed before, which a watch read again gives while the
        // new one comes, as one a chat's view kept out of sight held
        // (A131), is no version that came: it waits for that one.
        if (_kept && !next.isLoading) {
          _kept = false;
          if (view.version != _shown) _cover();
        }
        _loadIfNew(view);
        _forgetDeleted(last?.value, view);
      }
    }, fireImmediately: true);
    // As its chat goes, what the window drew of the page, while it still
    // stands there, for the next pane of it to show until its view paints
    // (L195); back before it went, nothing.
    ref.listenManual(panelOwnerProvider, (was, now) {
      if (was == widget.owner && now != widget.owner) {
        _shoot();
      } else if (now == widget.owner) {
        _leaving?.dispose();
        _leaving = null;
      }
    });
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
    // Where it stands is told for Reopen and the panel the chat area leaves
    // once it shows: as it opens, or once its warm chat does (A65).
    if (!_told && WarmScope.of(context) == null) {
      _told = true;
      _spots.tell(widget.page, _spotNow, here: _spotHere);
    }
    // The layer follows the app's theme, as it changes.
    if (_shown != null) unawaited(_theme());
    _marginIn.duration = Motion.of(context).medium;
    // It stands as it opens, and moves as it changes after.
    if (!_marginInSet) {
      _marginInSet = true;
      _marginIn.value = _margin ? 1 : 0;
    } else {
      _moveMargin();
    }
  }

  /// Brings the margin in beside the page as its threads come, or takes it
  /// out as they go, docked and given the window.
  void _moveMargin() {
    if (_margin) {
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
    // What's picked for it to show opens in the sheet; beside the page, the
    // margin shows it.
    if (widget.goes != oldWidget.goes) {
      _listOpen = _sheeted && widget.shows is! PageList;
    }
    // Opened again, or something else shown, the question stands as a
    // focused card.
    if (widget.goes != oldWidget.goes || widget.shows != oldWidget.shows) {
      _leaveOption();
    }
    _moveMargin();
  }

  /// Takes the page's surface, the one kept as the last pane of it in its
  /// panel left it, or a new one, and hears it.
  void _makeSurface() {
    final (surface, left, shot) = _views.take(widget.owner, widget.page);
    _surface = surface;
    _heard = _surface.events.listen(_hear);
    _goneHeard = _surface.gone.listen((_) => _reopen());
    if (left is _Left) {
      _takeUp(left, shot);
    } else {
      shot?.dispose();
    }
  }

  /// Takes up the page as the pane before left it, its view kept: it shows
  /// that version, where it stood, with its layer, its colours and its
  /// places, nothing loading, nothing going anywhere. What the window drew
  /// of it then, [shot], stands in its place until the view, built again,
  /// paints, in the same spot, with nothing moving (L195).
  void _takeUp(_Left left, WindowShot? shot) {
    if (shot != null) {
      _shot = shot;
      final surface = _surface;
      unawaited(
        surface.drawn(within: const Duration(seconds: 1)).whenComplete(() {
          if (_shot != shot) return;
          _shot = null;
          shot.dispose();
          if (mounted) setState(() {});
        }),
      );
    }
    _kept = true;
    _covered = false;
    _wentFor = widget.goes;
    _shown = left.version;
    _address = left.address;
    _y = left.y;
    _themed = left.themed;
    _put = left.put;
    _ownBarShows = left.ownBar;
    _noting = left.noting;
    _viewport = left.viewport;
    _places.value = left.places;
    _showingNotes = left.showingNotes;
    _showingQuestions = left.showingQuestions;
    _scroll.value = left.scroll;
    // Warm, out of sight, it tells it shows, as a page that loaded does
    // (A65), once the frame it builds in is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (WarmScope.here(context) case final warm?) {
        ref.read(warmChatProvider.notifier).pageShows(warm);
      }
    });
  }

  /// What the pane has of the page as it goes, for the next pane of it to
  /// take up with its view, once it shows a version.
  _Left? _left() => switch (_shown) {
    final version? => _Left(
      version: version,
      address: _address,
      y: _y,
      themed: _themed,
      put: _put,
      ownBar: _ownBarShows,
      noting: _noting,
      viewport: _viewport,
      places: _places.value,
      showingNotes: _showingNotes,
      showingQuestions: _showingQuestions,
      scroll: _scroll.value,
    ),
    null => null,
  };

  /// Keeps what the window drew of the page as its chat goes, for its view
  /// to be kept with: only a version it shows, whole, out from under the
  /// well, a new note's card not being written.
  void _shoot() {
    _leaving?.dispose();
    _leaving = null;
    if (_shown == null || _covered || _composing) return;
    if (_viewPlace.currentContext?.findRenderObject()
        case final RenderBox box) {
      _leaving = WindowShots.shoot(box);
    }
  }

  /// Puts the panel's well in the page's place until it loads where you
  /// were.
  void _cover() {
    if (_covered) return;
    // What the window drew of a version it no longer shows goes.
    _shot?.dispose();
    _shot = null;
    if (_built) {
      setState(() => _covered = true);
    } else {
      _covered = true;
    }
  }

  /// The view's renderer went, as Android ends it under memory pressure
  /// (A93): the page opens again from the server's copy in a new view,
  /// where it stood, at its state and as far down as it last told.
  void _reopen() {
    if (!mounted) return;
    final gone = _surface;
    unawaited(_heard.cancel());
    unawaited(_goneHeard.cancel());
    _handed = _spotHere();
    _views.release(gone, null);
    _shot?.dispose();
    _shot = null;
    _makeSurface();
    setState(() {
      _shown = null;
      _loading = null;
      _put = null;
      _ctrl = false;
      _covered = _downIn(_handed);
    });
    if (ref.read(pageViewProvider(widget.page)).value case final view?) {
      unawaited(_load(view));
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    _leaveEscapes?.call();
    _spots.forget(widget.page, _spotNow);
    unawaited(_heard.cancel());
    unawaited(_goneHeard.cancel());
    // Kept while its chat is away, or let go (L192), with what the window
    // last drew of it (L195).
    _views.release(
      _surface,
      _composing ? null : _left(),
      version: _shown,
      shot: _leaving,
    );
    _shot?.dispose();
    _shot = null;
    _optionRings?.cancel();
    _focus.dispose();
    _places.dispose();
    _cards.dispose();
    _rested.dispose();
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
    // A surface whose renderer went meanwhile loads nothing more, and tells
    // nothing of it ([_reopen]).
    final surface = _surface;
    bool stale() => !mounted || surface != _surface;
    _loading = view.version;
    try {
      final web = ref.read(pageWebProvider);
      // The first opens where the panel was opened for, or where it was
      // handed over; a new version where you were, as far down.
      final address = first
          ? _handed?.address ?? _addressFor(widget.shows, view)
          : _address;
      final y = first ? _handed?.y : await surface.scrollY();
      final url = await web.urlOf(
        widget.page,
        view.version,
        view.file,
        address: address,
      );
      if (stale()) return;
      await surface.load(url);
      if (stale()) return;
      _address = address;
      // A page loaded anew shows its own scrollbar, until the margin's
      // hides it again.
      _ownBarShows = true;
      // A page loaded anew takes the app's colours as they are now.
      _themed = null;
      await _theme();
      if (stale()) return;
      await surface.noting(_noting);
      if (y != null) {
        await surface.scrollTo(y);
        _y = y;
      }
      // Covered, it shows once the view draws it there.
      if (_covered) await surface.drawn();
      if (!mounted || stale()) return;
      setState(() {
        _shown = view.version;
        _put = null;
        _covered = false;
      });
      // Warm, out of sight, it tells once it shows (A65).
      if (WarmScope.here(context) case final warm? when first) {
        ref.read(warmChatProvider.notifier).pageShows(warm);
      }
    } catch (error, stack) {
      if (!stale()) {
        _report(error, stack, 'while loading a page');
        // What it shows of it shows, where it stands.
        if (_covered) setState(() => _covered = false);
      }
    } finally {
      if (_loading == view.version && !stale()) _loading = null;
    }
    // One that came meanwhile loads next.
    if (stale()) return;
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

  /// Whether [spot] stands down the page, which it loads at its top.
  static bool _downIn(PageSpot? spot) => (spot?.y ?? 0) > 0;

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
        reading
          ..named({address: name})
          ..standsAt(address);
        // The page left the option's state for another: its question
        // stands as a focused card again.
        if (_optionAt != null && _toOption == null && address != _optionAt) {
          setState(_leaveOption);
        }
      // A page its agent dropped takes no notes (S83).
      case PageNoteClick()
          when !(ref.read(agentPageProvider(widget.page))?.dropped ?? false):
        _compose(event);
      case PageNoteClick():
        break;
      // The window's keys, pressed in the page, do what they do anywhere in
      // its chat on the desktop, in a window narrowed to the phone's frame
      // too, as Ctrl+T asks for a new page (live.md, *A new page*;
      // navigation.md, *Doors, menus and keys*, rule 5).
      case PageKey(:final key):
        if (windowKeysWork(context, ref)) windowKey(ref, key);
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

  /// Tells the page the primary key, Ctrl or ⌘ on macOS, is held alone, or
  /// not, while it shows: the page itself may not hear it, under the
  /// window's keys. Another key with it makes it a shortcut's, which notes
  /// nothing.
  bool _key(KeyEvent event) {
    if (!mounted) return false;
    final bool held;
    if (isPrimary(event.logicalKey)) {
      if (event is KeyRepeatEvent) return false;
      held = widget.active && primaryHeld();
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

  /// Whether the phone's sheet is up: on a note being written, which it
  /// holds whenever one is, or on its list, a thread or a question.
  bool get _sheetUp => _sheeted && (_composing || _listOpen);

  /// Joins [EscapeOrder], as the last to, while the phone's sheet is up,
  /// and leaves it as the sheet goes: the page's other levels, the
  /// margin's, are the side panel's ([SidePanelNotifier.up]). A note being
  /// written beside the page takes Escape in its own box alone, while you
  /// write in it (navigation/p7, A): once you click away, or something
  /// covers it, Escape goes up a level, and the note keeps its words.
  void _orderEscape() {
    final takes = _sheetUp;
    if (takes == (_leaveEscapes != null)) return;
    if (takes) {
      _leaveEscapes = EscapeOrder.join(_escape);
    } else {
      _leaveEscapes!();
      _leaveEscapes = null;
    }
  }

  /// Escape, while the phone's sheet is up (navigation.md, *‹ goes up one
  /// level*; A79): the sheet goes back a level as Back does, a note being
  /// written in it the first of them, wherever the focus is.
  bool _escape() {
    if (!mounted || !widget.active || !_sheetUp) return false;
    _sheetBack();
    return true;
  }

  /// Back on the phone, and Escape (A78, A79): the note being written
  /// closes; a thread or a question in the sheet goes back to the sheet's
  /// list, and the list puts the sheet away, as a level of its own each.
  void _sheetBack() {
    if (_composing) return _closeComposer();
    if (widget.shows is! PageList) {
      return ref.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
    _putListAway();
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

  /// Threads: stands the threads in the margin beside the page, docked
  /// widening the panel (L57), or puts them away (A78); on the phone,
  /// brings the sheet, or puts it away.
  void _toggleList() {
    if (!_sheeted) {
      if (widget.threads) return _putThreadsAway();
      ref.read(sidePanelProvider.notifier).openPageThreads();
    } else if (_listOpen) {
      _putListAway();
    } else {
      setState(() => _listOpen = true);
    }
  }

  /// Puts the margin away, docked giving the panel's width back: nothing
  /// stays focused, and the ring goes.
  void _putThreadsAway() =>
      ref.read(sidePanelProvider.notifier).closePageThreads();

  /// Puts the phone's sheet away: what it showed goes with it, nothing
  /// stays focused, and the ring goes.
  void _putListAway() {
    setState(() => _listOpen = false);
    if (widget.shows is! PageList) {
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
    } else if (_toOption case final address?) {
      _toOption = null;
      await _quietly(_goToOption(address), 'while taking a page to an option');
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
          covered: _sheeted ? _sheetShareIn(context, _pageRoom) : 0,
        );
      case PageQuestionShows(:final question):
        final decision = _decision(question);
        if (decision == null) return;
        // On the phone, the sheet comes up on the list under it.
        await _surface.go(
          to(decision.pageAt ?? ''),
          path: decision.pageOn,
          covered: _phone ? _sheetShareIn(context, _pageRoom) : 0,
        );
      case PageList():
        return;
    }
  }

  /// Takes the page to [address], the state an option picked is drawn in,
  /// its question's element in the window's middle, or, on the phone, in
  /// the middle of the room above the sheet the question is in (asks/p1 A).
  Future<void> _goToOption(String address) async {
    final on = switch (widget.shows) {
      PageQuestionShows(:final question) => _decision(question)?.pageOn,
      _ => null,
    };
    await _surface.go(
      address,
      path: on,
      covered: _phone ? _sheetShareIn(context, _pageRoom) : 0,
    );
  }

  /// As the options picked for [question] go from [was] to [now]: the one
  /// picked last, as it is picked or ticked, takes the page to the state
  /// it's drawn in, with the question's ring and line there for a moment
  /// (asks/p1 A and n3). One drawn nowhere, and one unpicked or unticked,
  /// leave the page where it is.
  void _picked(DecisionId question, List<String>? was, List<String> now) {
    final option = now
        .where((id) => !(was ?? const <String>[]).contains(id))
        .lastOrNull;
    if (option == null) return;
    final address = ref
        .read(decisionViewProvider(question))
        .value
        ?.options
        .where((each) => each.id == option)
        .firstOrNull
        ?.address;
    if (address == null || address.isEmpty) return;
    _optionRings?.cancel();
    _optionRings = Timer(Motion.of(context).short + Motion.holdFor, () {
      if (mounted) setState(() => _optionRings = null);
    });
    setState(() {
      _optionAt = address;
      _toOption = address;
      _moments++;
    });
  }

  /// The question it shows stands as a focused card, its ring and line on
  /// its element, as no option's state shows.
  void _leaveOption() {
    _optionRings?.cancel();
    _optionRings = null;
    _optionAt = null;
    _toOption = null;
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
    // The threads stand beside the page for it (L57), the margin turning to
    // its cards from whatever it showed (navigation.md, *A note starts on
    // the page*; A78).
    if (!_sheeted) {
      final panel = ref.read(sidePanelProvider.notifier);
      if (widget.shows is PageQuestionShows) {
        panel.focusOnPage(const PageList());
      }
      panel.openPageThreads();
    }
    // In the sheet, an element it would cover is taken above it first, as a
    // picked thread's is, so you see what you note as you write (L55).
    if (_sheeted &&
        click.rect.bottom >
            click.viewport.height * (1 - _sheetShareIn(context, _pageRoom))) {
      unawaited(
        _quietly(
          _surface.go(
            null,
            path: click.path,
            text: click.text,
            covered: _sheetShareIn(context, _pageRoom),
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

  /// Sends [words], the new note's, with the [images] they carry, which the
  /// box took out as it sent, and puts them back if this throws, saying why
  /// ([_notSent]).
  Future<void> _send(String words, List<YourImage> images) async {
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
        images: images,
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
        images: images,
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
    _built = true;
    final palette = Palette.of(context);
    final page = ref.watch(agentPageProvider(widget.page));
    // Dropped as it shows, it takes no more notes: Note turns off, and a
    // note being written goes (S83).
    ref.listen(
      agentPageProvider(widget.page).select((page) => page?.dropped ?? false),
      (_, dropped) {
        if (!dropped) return;
        if (_noting) _toggleNoting();
        if (_composing) _closeComposer();
      },
    );
    final view = ref.watch(pageViewProvider(widget.page)).value;
    // Until its view comes, its chat's agent's face over where it will
    // stand, once it has been on its way a while; or why it couldn't be
    // read (A132; loading.md).
    final viewWait = waitOf(
      ref.watch(pageViewProvider(widget.page).select(readingOf)),
      reading: 'Reading the page',
      failed: "Couldn't read the page",
      again: () => readPageViewAgain(ref, widget.page),
    );
    final questions = ref.watch(pageQuestionsProvider(widget.page));
    final settled = ref.watch(pageSettledQuestionsProvider(widget.page));
    final reading = ref.watch(pageReadingProvider(widget.page));
    // Each option you pick of the question it shows takes the page to the
    // state it's drawn in (asks/p1 A).
    if (widget.shows case PageQuestionShows(:final question)) {
      ref.listen(
        decisionFieldProvider(question).select((field) => field.picked),
        (was, now) => _picked(question, was, now),
      );
    }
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
    // Escape's place, as the phone's sheet comes up or goes (A79): what it
    // takes is as it builds.
    _orderEscape();
    _wanted = PageLayer(
      notes: [
        for (final note in notes)
          LayerNote(id: note.id, path: note.path, text: note.text),
      ],
      questions: [
        for (final question in questions)
          if (question.pageOn != null)
            LayerQuestion(id: '${question.id.value}', on: question.pageOn),
        // Read for their places under Resolved (L135).
        for (final question in settled)
          if (question.pageOn != null)
            LayerQuestion(
              id: '${question.id.value}',
              on: question.pageOn,
              settled: true,
            ),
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
        // Until you pick, its element rings as a focused note's does; in
        // an option's state, for a moment from the pick, then not
        // (asks/p1 n3).
        PageQuestionShows(:final question) => switch (_decision(
          question,
        )?.pageOn) {
          final on? when _questionRings => (path: on, text: ''),
          _ => null,
        },
        PageList() => null,
      },
      ringMoment:
          !_composing && widget.shows is PageQuestionShows && _optionAt != null
          ? _moments
          : null,
    );
    _scheduleSync();

    void showVersion() =>
        unawaited(_quietly(_surface.firstChange(), 'while showing a change'));
    // Threads counts what waits on you: the page's questions and threads
    // (navigation.md, *One door per kind*; A78).
    final standing = ref.watch(pageStandingProvider(widget.page));
    final threads = standing.questions + standing.threads;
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
    // The chat that holds it, which its bar names, and whose agent its
    // notes go to (navigation/p6 A: "the page says so").
    final holder = page?.chat;
    final chatName = holder == null
        ? null
        : ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == holder)
                  .firstOrNull
                  ?.name,
            ),
          );
    final agent = holder == null ? null : ref.watch(agentNameProvider(holder));
    final pane = ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (phone)
            PagePhoneBar(
              page: page,
              shown: shown,
              threads: threads,
              listOpen: _listOpen,
              onList: _toggleList,
              onTitle: toItsCard,
            )
          else
            PageBar(
              page: page,
              chatName: chatName,
              shown: shown,
              expanded: expanded,
              changes: changes?.count ?? 0,
              canSee: shown != null && seen > 0 && seen < shown,
              noting: _noting,
              threads: threads,
              // On while the threads stand beside the page.
              listOpen: widget.threads,
              onSeen: shown == null
                  ? null
                  : () => unawaited(_seeIn(version: shown)),
              onNoting: page?.dropped ?? false ? null : _toggleNoting,
              onList: _toggleList,
              onBack: widget.onBack,
              onTitle: toItsCard,
              toSend: ref.watch(pageNotesToSendProvider(widget.page)),
            ),
          // Over the page, once its agent dropped it (S83).
          Fold(
            child: switch (page?.droppedAt) {
              final at? => _Dropped(at: at, view: view),
              null => null,
            },
          ),
          Expanded(
            child: ListenableBuilder(
              // As the margin slides in and out, and as its line moves.
              listenable: Listenable.merge([_marginIn, _marginWidth]),
              builder: (context, _) => LayoutBuilder(
                builder: (context, room) {
                  _pageRoom = room.maxHeight;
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
                  // The margin slides in from the panel's end as its threads
                  // come, and out as they go, docked and given the window
                  // alike (A78).
                  final grown = _sheeted ? 0.0 : _marginInCurved.value;
                  // The page keeps the width it gave the margin until the
                  // margin is out.
                  final besideMargin = !_sheeted && (margin || grown > 0);
                  final questionWhole = widget.shows is PageQuestionShows;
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
                  // A new view once its renderer went ([_reopen]), under the
                  // panel's well until it stands where you left it (L192). A
                  // kept view built again shows what the window drew of it
                  // until it paints (L195).
                  final surface = Stack(
                    key: _viewPlace,
                    fit: StackFit.expand,
                    children: [
                      ExcludeSemantics(
                        excluding: _covered,
                        child: IgnorePointer(
                          ignoring: _covered,
                          child: KeyedSubtree(
                            key: ObjectKey(_surface),
                            child: _surface.build(context),
                          ),
                        ),
                      ),
                      if (_shot case final shot?)
                        IgnorePointer(child: WindowShotView(shot: shot)),
                      if (_covered) ColoredBox(color: palette.well),
                      Positioned.fill(
                        child: IgnorePointer(
                          ignoring: viewWait == null,
                          child: WaitsFor(
                            wait: viewWait,
                            chat: ref.watch(
                              chatsProvider.select(
                                (chats) => chats.value
                                    ?.where((each) => each.id == page?.chat)
                                    .firstOrNull,
                              ),
                            ),
                            builder: (_) => const SizedBox(),
                          ),
                        ),
                      ),
                    ],
                  );
                  final pageView = ColoredBox(
                    color: palette.well,
                    child: Listener(
                      onPointerDown: _pageDown,
                      // The page is laid out at the screen's own width and
                      // drawn at its own pixels, as a browser shows it at
                      // 100%, under none of the app's zoom: the phone's
                      // (L56) and the desktop's (pages.md, *A page at
                      // 100%*; L189).
                      child: Unzoomed(child: surface),
                    ),
                  );
                  // In the sheet, what it holds: a new note, as it's written,
                  // else the list, a note's thread or a question whole.
                  final list = PageThreadList(
                    key: const ValueKey(PageList()),
                    page: widget.page,
                  );
                  final Widget? sheet = !_sheeted
                      ? null
                      : switch (widget.shows) {
                          _ when _composing && click != null => NewNoteCard(
                            key: const ValueKey('note'),
                            element: elementTitleOf(click.text, click.path),
                            name: click.name ?? reading.nameOf(click.address),
                            onQuestion: _questionOf(click),
                            page: widget.page,
                            agent: agent,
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
                          PageNoteShows(:final note) => SheetThread(
                            key: ValueKey(widget.shows),
                            page: widget.page,
                            note: note,
                            active: widget.active,
                            onShowVersion: showVersion,
                          ),
                          PageQuestionShows(:final question) => _SheetQuestion(
                            key: ValueKey(widget.shows),
                            page: widget.page,
                            id: question,
                            active: widget.active,
                            maxHeight: _sheetHeightIn(
                              context,
                              room.maxHeight,
                              keyboard: MediaQuery.viewInsetsOf(context).bottom,
                            ),
                          ),
                        };
                  // In the sheet, the thread or the question it holds draws
                  // its line.
                  final sheetThread = !_sheeted || !_listOpen || _composing
                      ? null
                      : switch (widget.shows) {
                          PageNoteShows(:final note) => '$_noteKey$note',
                          PageQuestionShows(:final question)
                              when _questionRings =>
                            '$_questionKey${question.value}',
                          PageQuestionShows() || PageList() => null,
                        };
                  return Stack(
                    fit: StackFit.expand,
                    // The phone's sheet runs under the system's bar (L128).
                    clipBehavior: Clip.none,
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
                        child: PageSheet(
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
                            moment: _moments,
                          ),
                          child: switch (heldInSheet(sheet)) {
                            final held? => ReadSelection(child: held),
                            null => null,
                          },
                        ),
                      ),
                      if (besideMargin)
                        Positioned(
                          // With a question whole, its own scrollbar at the
                          // margin's end, the page's stands at the page's
                          // edge, by the line between them (L109).
                          left:
                              marginLeft -
                              _PageScroll.besidePage(questionWhole),
                          top: 0,
                          bottom: 0,
                          width:
                              marginWidth +
                              _PageScroll.besidePage(questionWhole),
                          child: _PageScroll(
                            scroll: _scroll,
                            pageWidth: pageWidth,
                            atPage: questionWhole,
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
                            child: ReadSelection(
                              child: PageMargin(
                                page: widget.page,
                                shows: widget.shows,
                                active: widget.active,
                                places: _places,
                                showingNotes: _showingNotes,
                                showingQuestions: _showingQuestions,
                                pageWidth: pageWidth,
                                laidWidth: marginAtRest,
                                cards: _cards,
                                rested: _rested,
                                onShowVersion: showVersion,
                                onClose: _putThreadsAway,
                                composer: click == null || element == null
                                    ? null
                                    : (
                                        top: element.top,
                                        child: Grow(
                                          open: _composing,
                                          onGone: _composerGone,
                                          child: NewNoteCard(
                                            element: elementTitleOf(
                                              click.text,
                                              click.path,
                                            ),
                                            name:
                                                click.name ??
                                                reading.nameOf(click.address),
                                            onQuestion: _questionOf(click),
                                            page: widget.page,
                                            agent: agent,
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
                        ),
                      if (besideMargin)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ValueListenableBuilder(
                              valueListenable: _rested,
                              builder: (context, rested, _) => PageThreadLine(
                                card: margin
                                    ? _lineCard(element, rested)
                                    : null,
                                cards: _cards,
                                places: _places,
                                element: element,
                                pageWidth: pageWidth,
                                marginLeft: marginLeft,
                                moment: _moments,
                              ),
                            ),
                          ),
                        ),
                      // The line between the page and its margin (L95).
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
    // An @ in its notes and their threads names its chat's team first,
    // beside whichever chat it shows.
    final scoped = MentionsFor(chat: page?.chat, child: pane);
    if (!phone) return scoped;
    // On the phone, Back goes up the sheet's levels first ([_sheetBack]),
    // as it closes what's over a screen, and the next Back leaves the page.
    return PopScope(
      canPop: !_listOpen && !_composing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _sheetBack();
      },
      child: scoped,
    );
  }

  void _composerGone() {
    if (mounted && !_composing) setState(() => _note = null);
  }

  /// The card the light line goes from, in the margin: the composer's
  /// while you write a note, else the card [rested] on, among the cards,
  /// as a focused one's does (L127), else the focused note's, or the
  /// question whole in the margin, each while its element shows (design
  /// page 14, v9's step 3).
  String? _lineCard(Rect? element, String? rested) {
    if (_composing) return element == null ? null : _composerKey;
    final restedShows = switch (rested) {
      _ when widget.shows is PageQuestionShows => false,
      final key? when key.startsWith(_noteKey) => _showingNotes.contains(
        key.substring(_noteKey.length),
      ),
      final key? when key.startsWith(_questionKey) =>
        _showingQuestions.contains(key.substring(_questionKey.length)),
      _ => false,
    };
    if (restedShows) return rested;
    return switch (widget.shows) {
      PageNoteShows(:final note) when _showingNotes.contains(note) =>
        '$_noteKey$note',
      PageQuestionShows(:final question)
          when _showingQuestions.contains('${question.value}') &&
              _questionRings =>
        '$_wholeKey${question.value}',
      _ => null,
    };
  }
}

/// The margin's keys for a note's card, as `n:n3`, a question's, as `q:9`,
/// and the composer's.
const _noteKey = 'n:';
const _questionKey = 'q:';
const _composerKey = 'composer';

/// The note whose card the margin's [key] names, as its `rested` tells it;
/// none for a question's, the composer's or none (A101).
String? noteOfCard(String? key) => key != null && key.startsWith(_noteKey)
    ? key.substring(_noteKey.length)
    : null;

/// The light line's key for a question whole in the margin, as `whole:9`.
const _wholeKey = 'whole:';

/// The page's bar (design page 9's `.pbar`): its topic, the chat that
/// holds it (navigation/p6 A), given the window its file, and the version
/// it shows, cut at its end in a narrow panel;
/// once a version came since the one you saw, how many changes it outlines
/// and Seen; then Threads, the page's one (navigation.md, *A page's
/// questions are among its threads*), which counts its questions and
/// threads that wait on you, in the accent, and opens the margin and puts
/// it away, its icon alone docked (`#d-docked`), and Note, which turns note
/// mode on and off. Before Threads, the notes' switch, and on Together Send
/// notes with how many wait while any does, its words given the window
/// (S81).
class PageBar extends StatelessWidget {
  const PageBar({
    super.key,
    required this.page,
    required this.chatName,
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
    this.title,
    this.detail,
    this.lens,
  });

  final AgentPage? page;

  /// What its title says, a review's (A101), in the topic's place; null
  /// for the page's topic.
  final String? title;

  /// What it says given the window after the chat, in the file's place: a
  /// review's head and commits; null for the page's file.
  final String? detail;

  /// What stands in the changes' place, before Seen: a review's Since your
  /// review; null for the changes since you looked.
  final Widget? lens;

  /// The name of the chat that holds it, after its title; null while the
  /// window doesn't list that chat.
  final String? chatName;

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

  /// How many of the page's questions and threads wait on you.
  final int threads;

  /// Whether the margin shows.
  final bool listOpen;

  final VoidCallback? onSeen;

  /// Turns Note on or off; null for a page that takes no notes, one its
  /// agent dropped, whose bar has no Note.
  final VoidCallback? onNoting;
  final VoidCallback onList;

  /// Back to Pages, leaving the page from any depth (L115); null for none.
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
                    // Its tip says where it goes (navigation.md, *‹ goes up
                    // one level*; A79, L115).
                    if (onBack != null)
                      BackButtonGhost(label: 'Back to Pages', onPressed: onBack)
                    else
                      Glyph(Glyphs.web, size: 14, color: palette.ink3),
                    if (page != null) ...[
                      _TitleLink(
                        onPressed: onTitle,
                        child: Text(
                          title ?? page.topicLabel,
                          style: TextStyle(
                            fontSize: FontSizes.m,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      // The chat that holds it (navigation/p6 A).
                      ?switch (chatName) {
                        final name? => Text(name),
                        null => null,
                      },
                      if (expanded)
                        Flexible(
                          child: Text(
                            detail ?? page.file,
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
              if (lens case final lens?)
                LayoutId(id: _BarPart.changes, child: lens)
              else if (canSee && changes > 0)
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
                      count: threads == 0 ? null : threads,
                      you: true,
                      on: listOpen,
                      ghost: true,
                      onPressed: onList,
                    ),
                    if (onNoting case final onNoting?)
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
/// and its chat, muted; and Threads, its icon and how many of the page's
/// questions and threads wait on you, as docked, which brings them up in
/// the sheet and puts them away. A review's (A103) is its own [title] over
/// its [detail], its project and its chat.
class PagePhoneBar extends ConsumerWidget {
  const PagePhoneBar({
    super.key,
    required this.page,
    required this.shown,
    required this.threads,
    required this.listOpen,
    required this.onList,
    required this.onTitle,
    this.title,
    this.detail,
    this.actions = const [],
  });

  final AgentPage? page;
  final int? shown;
  final int threads;
  final bool listOpen;
  final VoidCallback onList;

  /// What it holds before Threads, as a file's Wrap (review-speed/p4 n3).
  final List<Widget> actions;

  /// What its title does: go back to the chat, at the message that brought
  /// the page.
  final VoidCallback? onTitle;

  /// What it says in the page's title's place, and under it in place of
  /// its version and its chat.
  final String? title;
  final String? detail;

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
    final under =
        detail ?? [if (shown != null) 'v$shown', ?chatName].join(' · ');
    return PhoneAppBar(
      // ← leaves the page from any depth, where the system's Back goes up
      // the sheet's levels first, as Escape does (L115).
      onBack: () => Navigator.of(context).pop(),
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
                title ?? page?.titleLabel ?? '',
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
        ...actions,
        _BarButton(
          glyph: Glyphs.thread,
          label: 'Threads',
          shows: false,
          count: threads == 0 ? null : threads,
          you: true,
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
/// points tall, unless given its [height]. A count of what waits on [you]
/// is in the accent, as a chat's door's is (design page 14's `.n.you`). A
/// toggle whose look stays is [toggled] for screen readers alone. A new
/// icon crosses into the old one, as a small change of state does
/// (motion.md).
class _BarButton extends StatefulWidget {
  const _BarButton({
    required this.glyph,
    required this.label,
    required this.on,
    required this.onPressed,
    this.shows = true,
    this.count,
    this.you = false,
    this.ghost = false,
    this.height = 28,
    this.glyphSize = 14,
    this.toggled,
  });

  final GlyphData glyph;

  /// How large its icon is: 14 points, unless given.
  final double glyphSize;
  final String label;
  final bool shows;
  final int? count;

  /// Whether [count] is of what waits on you.
  final bool you;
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
                      size: widget.glyphSize,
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
                    CountPill(
                      count,
                      across: 16,
                      side: 4,
                      decoration: BoxDecoration(
                        color: widget.you
                            ? palette.accent
                            : widget.on
                            ? palette.page
                            : palette.hoverRaised,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 1,
                        color: widget.you ? palette.onAccent : palette.ink,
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

/// What the element at [path] is called, as a note on it says it: as
/// [elementNameOf] says it, from its [text] and the tag its path ends on.
String elementTitleOf(String text, String path) =>
    elementNameOf(text, tagOfPath(path));

/// What [note]'s thread is called for a screen reader, on [element]: your
/// note on it, or, a unit's reviewer's finding (S131), the reviewer's.
String threadLabelOf(PageNote note, String element) => switch (note.first) {
  PageEntry(kind: PageEntryKind.finding, :final by) =>
    "${by ?? 'Its reviewer'}'s finding on $element",
  _ => 'Your note on $element',
};

/// What [note] on page [page] is on, as its card's `On “…”` says it, and
/// what follows it: its element and its state, or Gone once the page lost
/// it; a review's note its file and lines, then `changed since` its commit
/// once a later head changed them, else nothing (A101; round 2's note
/// state).
({String element, String rest}) noteOnOf(
  WidgetRef ref,
  PageId page,
  PageNote note,
) {
  if (ref.watch(agentPageProvider(page))?.review ?? false) {
    final changed = ref.watch(
      reviewProvider(page).select(
        (review) => review.value?.state.changed.contains(note.id) ?? false,
      ),
    );
    return (
      element: reviewLinesLabel(note.path),
      rest: changed ? 'changed since ${shortSha(note.address)}' : '',
    );
  }
  final reading = ref.watch(pageReadingProvider(page));
  return (
    element: elementTitleOf(note.text, note.path),
    rest: reading.gone(note.id) ? 'Gone' : reading.nameOf(note.address),
  );
}

/// What's on the page, in the phone's sheet, as tall as it is up to the
/// sheet's room (design page 9, *Its threads*): its open questions first,
/// each with its code and its question, where it stands, and what it's on
/// at which state; then its threads in page order, each with its first
/// line, its replies, a dot before them while one is a reply you haven't
/// read, and what it's on at which state, those whose element is gone
/// last; then Resolved, folded to how many, which a tap opens: its settled
/// questions, each with what settled it, then its resolved threads (L135).
/// A question that settles folds away from the questions, and opens in
/// under Resolved while that is open. Picking one shows it in the sheet, a
/// question whole (A78), and takes the page to it. With no threads, it says
/// how to pin one.
class PageThreadList extends HookConsumerWidget {
  const PageThreadList({super.key, required this.page});

  final PageId page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final reading = ref.watch(pageReadingProvider(page));
    final view = ref.watch(pageViewProvider(page)).value;
    final resolvedOpen = useState(false);
    final scroll = useWheelGlideController();
    final listed = {
      for (final listed in ref.watch(listedDecisionsProvider))
        listed.decision.id: listed.question,
    };
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final settled = questionsInPageOrder(
      ref.watch(pageSettledQuestionsProvider(page)),
      reading,
    );
    final leaving = useLeavingQuestions(questions);
    final fresh = useFreshQuestions(settled);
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
      text: note.words,
      stands: standsOf(note, row),
      unread: note.unread,
      // What it's on as its card says it: a review's note its file and
      // lines (A103).
      on: switch (noteOnOf(ref, page, note)) {
        (:final element, :final rest) => onLineOf(element, rest),
      },
      faded: !note.open || reading.gone(note.id),
      onTap: () => panel.showOnPage(PageNoteShows(note.id)),
    );
    Widget questionRowOf(Decision question) => switch (pageStandsOf(
      question,
      ref.watch(agentNameProvider(question.chat)),
    )) {
      (:final stands, :final after) => _ListRow(
        key: ValueKey(question.id),
        glyph: Glyphs.decide,
        accent: question.open,
        lead: '${question.codeLabel} · ',
        text: listed[question.id] ?? questionTextOf(ref, question),
        stands: question.open ? stands : settledStandsOf(question),
        on: [
          onLineOf(
            reading.questionsOn[question.id],
            reading.nameOf(question.pageAt ?? ''),
          ),
          if (question.open) ?after else ?settledTitleOf(question),
        ].where((part) => part.isNotEmpty).join(' · '),
        faded: !question.open,
        // Whole in the sheet, as Needs you opens it (A78).
        onTap: () => panel.showOnPage(PageQuestionShows(question.id)),
      ),
    };
    // Fading at its foot while more of it stands below, its scroll handing
    // the sheet a pull past its top (A96).
    return SheetFade(
      child: ListView(
        controller: _InPageSheet.scrollOf(context) ?? scroll,
        primary: false,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        children: [
          _SheetTitleRow(
            page: row,
            count: threads.length,
            toSend: ref.watch(pageNotesToSendProvider(page)),
          ),
          if (questions.isNotEmpty || leaving.leaving.isNotEmpty) ...[
            // The heading folds away with its last question (motion.md,
            // Lists).
            Grow(
              key: const ValueKey('questions'),
              open: questions.isNotEmpty,
              grows: false,
              onGone: () {},
              child: _Section(label: 'Questions', count: '${questions.length}'),
            ),
            for (final question in questions)
              Grow(
                key: ValueKey(question.id),
                open: true,
                grows: false,
                onGone: () {},
                child: questionRowOf(question),
              ),
            // A question that settled, as it was, folding away (L135).
            for (final MapEntry(key: id, value: question)
                in leaving.leaving.entries)
              Grow(
                key: ValueKey(id),
                open: false,
                grows: false,
                onGone: () => leaving.gone(id),
                child: questionRowOf(question),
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
                'Long-press anything on the page to pin a note to it.',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: 1.4,
                  color: palette.ink3,
                ),
              ),
            ),
          for (final note in threads) rowOf(note),
          if (resolved.isNotEmpty || settled.isNotEmpty) ...[
            ResolvedRow(
              count: settled.length + resolved.length,
              open: resolvedOpen.value,
              onTap: () => resolvedOpen.value = !resolvedOpen.value,
            ),
            Fold(
              child: resolvedOpen.value
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Its questions above its threads, as the open
                        // list has them (L135).
                        for (final question in settled)
                          Grow(
                            key: ValueKey(question.id),
                            open: true,
                            grows: fresh.contains(question.id),
                            onGone: () {},
                            child: questionRowOf(question),
                          ),
                        for (final note in resolved) rowOf(note),
                      ],
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

/// The open [questions] that left them since the last build, each as it
/// was, by its id (L135): its row or card folds away where it stood, and
/// whoever shows it takes it out as its fold ends.
({Map<DecisionId, Decision> leaving, void Function(DecisionId) gone})
useLeavingQuestions(List<Decision> questions) {
  final was = useRef(questions);
  final leaving = useRef(<DecisionId, Decision>{});
  final gone = useState(0);
  final open = {for (final question in questions) question.id};
  for (final question in was.value) {
    if (!open.contains(question.id)) {
      leaving.value.putIfAbsent(question.id, () => question);
    }
  }
  leaving.value.removeWhere((id, _) => open.contains(id));
  was.value = questions;
  return (
    leaving: {...leaving.value},
    gone: (id) {
      leaving.value.remove(id);
      gone.value++;
    },
  );
}

/// The ids of the settled [questions] that weren't among them at the last
/// build (L135), which open in where they show, as one that settles while
/// Resolved is open does; none at the first build, where they all stand.
Set<DecisionId> useFreshQuestions(List<Decision> questions) {
  final known = useRef<Set<DecisionId>?>(null);
  final ids = {for (final question in questions) question.id};
  final fresh = switch (known.value) {
    null => const <DecisionId>{},
    final known => ids.difference(known),
  };
  known.value = ids;
  return fresh;
}

/// A page's [question] as its row and card say it once it isn't listed
/// open: its `#` line, as the server or its view has it, else its topic and
/// code.
String questionTextOf(WidgetRef ref, Decision question) =>
    question.question.isNotEmpty
    ? question.question
    : ref.watch(decisionViewProvider(question.id)).value?.question ??
          question.topicLabel;

/// Where [note] stands, as a list's row and a folded card say it after its
/// first line: `Waits` while words of yours in it wait for Send notes on
/// [page], its row (S81), then `Queued` until its agent is given them
/// (L96), else its replies ([repliesOf]).
String standsOf(PageNote note, AgentPage? page) => switch (page) {
  final page? when note.waitsOn(page) => 'Waits',
  final page? when note.queuedOn(page) => 'Queued',
  _ => repliesOf(note),
};

/// The head of the page's list in its sheet, on the phone, its title row
/// (design page 21, A page's threads; L128): Threads at a sheet's title's
/// size with how many are open, [count], and at its end, for an agent's
/// [page], Send notes with its words while your notes wait on it, [toSend]
/// of them (S81), then the notes' switch, its tip on a long press.
class _SheetTitleRow extends StatelessWidget {
  const _SheetTitleRow({
    required this.page,
    required this.count,
    required this.toSend,
  });

  final AgentPage? page;
  final int count;
  final int toSend;

  @override
  Widget build(BuildContext context) {
    final page = this.page;
    // Its words where the rows' stand.
    final title = SheetTitle(
      title: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Threads'),
            TextSpan(
              text: '  $count',
              style: TextStyle(
                fontSize: SheetSizes.words,
                fontWeight: FontWeight.w500,
                color: Palette.of(context).ink3,
              ),
            ),
          ],
        ),
      ),
      trailing: [
        if (page != null) ...[
          _SendNotes(page: page, count: toSend, shows: true),
          _NotesSwitch(page: page, sheet: true),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _onSheetSide),
      child: title,
    );
  }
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

/// A thread's Resolve, on its head (L117; decisions.md, *The agent
/// resolves a note with the version that answers it*): an icon with its
/// tip, which resolves [note] on [page] as you ([_resolveIn]).
class _Resolve extends ConsumerWidget {
  const _Resolve({required this.page, required this.note});

  final PageId page;
  final String note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final button = IconButtonGhost(
      glyph: Glyphs.check,
      label: 'Resolve',
      onPressed: () => unawaited(
        _resolveIn(
          ProviderScope.containerOf(context, listen: false),
          page,
          note,
        ),
      ),
    );
    return FormFactor.of(context) == FormFactor.phone
        ? button
        : Tooltip(message: 'Resolve', child: button);
  }
}

/// Resolves your note [note] on [page] as you (L117), the same resolve its
/// agent's `ruddr note resolve` makes: once the server takes it, the
/// margin or the sheet that showed it goes back to the page's threads, its
/// card folding into Resolved. One the server refuses is reported. Read
/// through [container], as the card that asked folds away meanwhile.
Future<void> _resolveIn(
  ProviderContainer container,
  PageId page,
  String note,
) => _reported(
  container.read(backendProvider).resolvePageNote(page, note).then((_) {
    if (container.read(sidePanelProvider).pageShows == PageNoteShows(note)) {
      container.read(sidePanelProvider.notifier).focusOnPage(const PageList());
    }
  }),
  'while resolving a note',
);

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
  const _NotesSwitch({required this.page, this.sheet = false});

  final AgentPage page;

  /// Whether it ends the phone's sheet's title row, at the sheet's sizes: as
  /// tall as the row, its icon a sheet's (L128).
  final bool sheet;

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
      height: sheet ? 40 : 28,
      glyphSize: sheet ? SheetSizes.glyph : 14,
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
/// element with no name, and its element alone with no state, as a
/// review's note's lines (A101).
String onLineOf(String? element, String state) => switch (element) {
  final element? when element.isNotEmpty && state.isEmpty => 'On “$element”',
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
/// haven't read, and under them what it's on at which state. Its words are
/// the first line of [text], a note's or a question's, as its bubble reads
/// it (A69), after [lead].
class _ListRow extends HookWidget {
  const _ListRow({
    super.key,
    required this.glyph,
    required this.text,
    required this.stands,
    required this.on,
    required this.onTap,
    this.lead = '',
    this.unread = false,
    this.accent = false,
    this.faded = false,
  });

  final GlyphData glyph;
  final String text;
  final String lead;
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
        child: Unselected(
          joins: true,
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
                                child: MessageLine(
                                  text,
                                  lead: lead,
                                  first: true,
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

/// The room the page keeps above the sheet in a window shorter than a
/// desktop's, for the tap that closes it (L122).
const _aboveSheet = 48.0;

/// How tall the sheet is at the most, on the phone, from the foot of the
/// page's [room] (design page 9, *Its threads*): its lower half, above which
/// a note's element is brought; in a window shorter than a desktop's, as on
/// a phone turned sideways, all but [_aboveSheet] of it, whatever it holds,
/// so that a page's question opens whole there; and while the [keyboard] is
/// up, all it leaves, the keyboard taking the [_aboveSheet] first as it
/// rises and giving it back as it goes, so where you write stands whole
/// over it (L122).
double _sheetHeightIn(
  BuildContext context,
  double room, {
  double keyboard = 0,
}) =>
    MediaQuery.sizeOf(context).height * Zoom.factorOf(context) <
        FormFactor.desktopFromHeight
    ? math.max(0.0, room - math.max(keyboard, _aboveSheet))
    : room / 2;

/// The share of the page's [room] the sheet covers at the most
/// ([_sheetHeightIn]), from its foot.
double _sheetShareIn(BuildContext context, double room) =>
    room > 0 ? _sheetHeightIn(context, room) / room : 0;

/// The sheet's insets (page 9's `.psheet`), its top's alone, the room its
/// grab takes with what stands above and under it (`.grab`), and the gap
/// between what it holds: at the phone's sizes, the grab
/// [SheetSizes.underGrab] over what it holds (L128). Its sides' and its
/// foot's are a question's small grey margin round its ground (phone/p2
/// B), and what else it holds stands [_heldSide] further in, its words at
/// [SheetSizes.side] as its rows and its thread stand them in, and
/// [SheetSizes.overBar] over its foot ([heldInSheet]).
const _sheetTop = 6.0;
const _sheetEdge = 8.0;
const _sheetInsets = EdgeInsets.fromLTRB(
  _sheetEdge,
  _sheetTop,
  _sheetEdge,
  _sheetEdge,
);
const _sheetInside = SheetSizes.side - _sheetEdge;
const _heldSide = _sheetInside - _onSheetSide;
const _grabRoom = 2 + 4 + SheetSizes.underGrab - _sheetGap;
const _sheetGap = 4.0;

/// What the page's sheet holds, at the phone's sizes (L128): a question
/// whole as it is, its ground inset at the sheet's edge; anything else
/// [_heldSide] further in, its words at [SheetSizes.side], and
/// [SheetSizes.overBar] over its foot, keyed as what it holds, so that one
/// still cross-fades into the next.
Widget? heldInSheet(Widget? held) => held == null || held is _SheetQuestion
    ? held
    : Padding(
        key: held.key,
        padding: const EdgeInsets.fromLTRB(
          _heldSide,
          0,
          _heldSide,
          SheetSizes.overBar - _sheetEdge,
        ),
        child: held,
      );

/// A thread's head in the sheet (`.ps-nav`): its buttons' height, and the
/// room under them.
const _navHeight = 28.0;
const _navUnder = 4.0;

/// How far in a thread or a note stands on the sheet itself, with no box
/// of its own (`.psheet .card`): its top's alone, and its sides', as far
/// as the list's rows stand their words in, so that both stand at the
/// phone's [SheetSizes.side] ([_heldSide]; L128).
const _onSheetTop = 2.0;
const _onSheetSide = 8.0;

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
/// note, as tall as it is up to [_sheetHeightIn] of the room, one
/// cross-fading into the next as the sheet glides to its height. It rises
/// from the room's foot as it comes, and goes back down once [child] is
/// null, holding what it held (motion.md, *Phone*). It stands on the
/// phone's keyboard while that is up (L56). While it holds
/// something, [line] draws the light line from it, told where the sheet
/// stands in the room and what tells it moved. It follows a swipe on its
/// grab or its head, as the popover's sheet does ([SheetSwipe]), and a
/// swipe that closes it, or a tap on the page above it, calls [onClose]
/// (L97). Holding more than its half, it is pulled up by its grab, or by
/// its list once that's at its top, to the room under the app bar, the
/// page dimmed under it and the light line gone, and rests again pulled
/// down, as the popover's sheet does ([SheetRests]; A96).
class PageSheet extends StatefulWidget {
  const PageSheet({
    super.key,
    required this.child,
    required this.line,
    required this.onClose,
  });

  final Widget? child;
  final Widget Function(Rect? Function() sheet, Listenable moving) line;
  final VoidCallback onClose;

  @override
  State<PageSheet> createState() => _PageSheetState();
}

class _PageSheetState extends State<PageSheet>
    with TickerProviderStateMixin
    implements SheetMoves {
  /// Where it is on its rise, from the room's foot at 0 to its place at 1:
  /// on the one curve as it rises and goes back down, and with the finger
  /// as a swipe takes it.
  late final AnimationController _rise = AnimationController(vsync: this)
    ..addStatusListener((status) {
      // Down, it lets what it held go, and rests again.
      if (status.isDismissed && mounted) {
        _rests.reset();
        setState(() {});
      }
    });

  /// Where it rests and where it's pulled up to, and the scroll of its
  /// list, which hands it a pull past the list's top (A96).
  late final SheetRests _rests;
  late final _scroll = SheetScroll(this);
  late final _lineShows = ReverseAnimation(_rests.pulled);

  /// How dim the page under it is: as far as it's pulled up, and as far as
  /// it stands on its rise, so that the dim goes as it goes.
  late final Animation<double> _dims = _Times(_rests.pulled, _rise);

  @override
  void initState() {
    super.initState();
    _rests = SheetRests(vsync: this)..pulled.addListener(_pulled);
  }

  /// Whether it's pulled up, part of the way or all of it, which what it
  /// holds hears ([_InPageSheet]).
  var _pulledUp = false;

  void _pulled() {
    final up = _rests.pulled.value > 0;
    if (up != _pulledUp && mounted) setState(() => _pulledUp = up);
  }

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
  late final Listenable _moved = Listenable.merge([_rise, _laidOut]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rise.duration = Motion.of(context).medium;
    if (widget.child != null && _rise.isDismissed) _up();
  }

  @override
  void didUpdateWidget(PageSheet oldWidget) {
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
    _scroll.dispose();
    _rests.dispose();
    _laidOut.dispose();
    _rise.dispose();
    super.dispose();
  }

  /// To its place from where it is, on the one curve.
  void _up() => unawaited(_rise.animateTo(1, curve: Motion.curve));

  /// How tall the sheet is, once laid out.
  double? get _height => _panel.currentContext?.size?.height;

  /// Takes the sheet down by [delta], as a swipe does, or back up to its
  /// place, and closes it once it gets to the foot; pulled up, it rests
  /// again first, and holding more than its half, a pull up past its place
  /// pulls it up ([SheetRests]). Returns what of [delta] it doesn't take.
  @override
  double follow(double delta) {
    final height = _height;
    if (widget.child == null || height == null || height == 0) return 0;
    return _rests.follow(_rise, height, delta, widget.onClose);
  }

  /// Let go at [velocity] down, it closes or settles back, or between its
  /// rests settles on one.
  @override
  void let(double velocity) {
    if (widget.child == null) return;
    _rests.let(
      _rise,
      _height ?? 0,
      velocity,
      Motion.of(context).medium,
      widget.onClose,
    );
  }

  @override
  bool get moving => widget.child == null || _rise.value < 1 || _rests.between;

  @override
  bool get rises =>
      widget.child != null && _rise.value >= 1 && _rests.rises(_height ?? 0);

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
    // Its ground runs under the system's bar at the screen's foot, which
    // the room stands over (L128); with the keyboard up, none is left.
    final bar = MediaQuery.paddingOf(context).bottom;
    // The keyboard, up, pushes it up to stand on it (L56).
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return LayoutBuilder(
      builder: (context, room) {
        // Where it rests, and pulled up, the room under the app bar (A96).
        // Each with the system's bar its ground runs under (L128).
        final rest =
            bar + _sheetHeightIn(context, room.maxHeight, keyboard: keyboard);
        _rests
          ..rest = rest
          ..full = math.max(
            rest,
            bar + room.maxHeight - keyboard - SheetSwipe.underAppBar,
          );
        // A thread or a question whole hands it its pulls as the list
        // does, and a question pulled up takes the height of these
        // rests, built after them: the last layout's are a keyboard's
        // as it goes.
        final content = SheetPulls(
          sheet: this,
          child: _InPageSheet(
            scroll: _scroll,
            tallest: _pulledUp ? _rests.full - bar : null,
            child: AnimatedSwitcher(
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
            ),
          ),
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // Pulled up, the page under it dims as under a sheet over the
            // screen (page 21, Pulled up), and brightens as it goes.
            Positioned.fill(
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: _dims,
                  child: ColoredBox(color: palette.scrim),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: keyboard - bar,
              // Below the screen's foot, it doesn't show. A tap outside it, on
              // the page above, closes it.
              child: TapRegion(
                onTapOutside: _downOutside,
                onTapUpOutside: _upOutside,
                child: ClipRect(
                  clipper: const _AboveFoot(),
                  child: SlideTransition(
                    position: _slide,
                    child: _LaidOut(
                      onLaidOut: (_) => _laidOut.value++,
                      child: ListenableBuilder(
                        listenable: _rests.pulled,
                        builder: (context, _) {
                          // On its way up, and up, as tall as it's been pulled,
                          // what it holds taking all of that.
                          final pulled = _rests.pulled.value > 0;
                          return ConstrainedBox(
                            key: _panel,
                            constraints: pulled
                                ? BoxConstraints.tightFor(height: _rests.height)
                                : BoxConstraints(maxHeight: rest),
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
                                      follow(details.primaryDelta!),
                                  onVerticalDragEnd: (details) =>
                                      let(details.velocity.pixelsPerSecond.dy),
                                  child: Padding(
                                    padding: _sheetInsets.copyWith(
                                      bottom: _sheetInsets.bottom + bar,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _grab,
                                        const SizedBox(height: _sheetGap),
                                        Flexible(
                                          // Pulled up, what it holds takes the
                                          // sheet's height with the finger.
                                          fit: pulled
                                              ? FlexFit.tight
                                              : FlexFit.loose,
                                          // Reduced motion takes its height at once:
                                          // an AnimatedSize given no time lays itself
                                          // out again as it lays out.
                                          child: motion.medium == Duration.zero
                                              ? content
                                              : AnimatedSize(
                                                  duration: motion.medium,
                                                  curve: Motion.curve,
                                                  alignment:
                                                      Alignment.topCenter,
                                                  child: content,
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Its light line, gone as it's pulled up over the page (A96).
            Positioned.fill(
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: _lineShows,
                  child: widget.line(_sheetAt, _moved),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// What the page's sheet on the phone tells what it holds (A96): the scroll
/// of its list, which hands the sheet a pull past the list's top, and how
/// tall it is at the most while it's pulled up, which a question whole
/// takes, as it does the sheet's half at rest.
class _InPageSheet extends InheritedWidget {
  const _InPageSheet({
    required this.scroll,
    required this.tallest,
    required super.child,
  });

  final SheetScroll scroll;
  final double? tallest;

  static _InPageSheet? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InPageSheet>();

  static SheetScroll? scrollOf(BuildContext context) => _of(context)?.scroll;

  static double? tallestOf(BuildContext context) => _of(context)?.tallest;

  @override
  bool updateShouldNotify(_InPageSheet oldWidget) =>
      scroll != oldWidget.scroll || tallest != oldWidget.tallest;
}

/// [first] times [next], as each moves.
class _Times extends CompoundAnimation<double> {
  _Times(Animation<double> first, Animation<double> next)
    : super(first: first, next: next);

  @override
  double get value => first.value * next.value;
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

/// [child], telling [onLaidOut] its size each time it is laid out.
class _LaidOut extends SingleChildRenderObjectWidget {
  const _LaidOut({required this.onLaidOut, super.child});

  final ValueChanged<Size> onLaidOut;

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

  ValueChanged<Size> onLaidOut;

  @override
  void performLayout() {
    super.performLayout();
    onLaidOut(size);
  }
}

/// A note's thread in the sheet, on the phone (design page 9, *A thread*): its
/// head, then the thread on the sheet itself, as its card in the margin
/// holds it but with no box of its own, and its field, the one box
/// (decisions.md, *A note is its thread*). Showing, its replies are read.
class SheetThread extends HookConsumerWidget {
  const SheetThread({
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
                label: threadLabelOf(
                  found,
                  elementTitleOf(found.text, found.path),
                ),
                child: _CardThread(
                  page: page,
                  note: found,
                  unread: unread,
                  onShowVersion: onShowVersion,
                ),
              ),
            ),
          ),
          // A finding's thread is its reviewer's, read-only (S131).
          if (!found.finding) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: _onSheetSide),
              child: _NoteField(page: page, note: found.id, open: found.open),
            ),
          ],
        ],
      ],
    );
  }
}

/// A page's question whole in the sheet, on the phone (A78; navigation.md,
/// *The phone*): its head, ‹ Threads back to the sheet's list, and which it
/// is of the page's open questions in page order, with ‹ and ›; then the
/// question as the margin holds it, the decision's header without its ‹,
/// [maxHeight] tall at the most, the sheet's share of the room, as it
/// cross-fades out too. In less room than its head, the decision's and its
/// box take, the decision's body gives way first, and then its head goes
/// out of sight above (L122). Its heads stand on the sheet's grey, and the
/// rest on the decision's own ground, inset with a small grey margin round
/// it (phone/p2 B; L128).
class _SheetQuestion extends ConsumerWidget {
  const _SheetQuestion({
    super.key,
    required this.page,
    required this.id,
    required this.active,
    required this.maxHeight,
  });

  final PageId page;
  final DecisionId id;
  final double maxHeight;

  /// Whether the pane shows: only then are its replies seen.
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final open = [
      for (final question in questionsInPageOrder(
        ref.watch(pageQuestionsProvider(page)),
        ref.watch(pageReadingProvider(page)),
      ))
        question.id,
    ];
    final at = open.indexOf(id);
    return ConstrainedBox(
      // Pulled up, the sheet's height there (A96).
      constraints: BoxConstraints(
        maxHeight: _InPageSheet.tallestOf(context) ?? maxHeight,
      ),
      child: _PageQuestion(
        page: page,
        id: id,
        active: active,
        // On the sheet's grey, the decision's own ground inset under its
        // head (phone/p2 B; L128).
        inset: true,
        above: Padding(
          padding: const EdgeInsets.fromLTRB(
            _heldSide,
            0,
            _heldSide,
            _sheetGap,
          ),
          child: _SheetNav(
            kind: 'question',
            onBack: () => panel.showOnPage(const PageList()),
            at: at < 0 ? null : (at, open.length),
            resolved: null,
            onStep: (by) => panel.showOnPage(
              PageQuestionShows(open[(at + by) % open.length]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A thread's head in the sheet (page 9's `.ps-nav`), or a question's
/// (A78): ‹ Threads, back to the list; and, for an open one, which it is of
/// the open ones of its [kind] in page order, as `1 of 3`, with ‹ and › to
/// the one before and the one after, round from the last to the first; for
/// a resolved thread, in their place, what resolved it.
class _SheetNav extends StatelessWidget {
  const _SheetNav({
    required this.onBack,
    required this.at,
    required this.resolved,
    required this.onStep,
    this.kind = 'thread',
  });

  final VoidCallback onBack;

  /// What it steps through, as ‹ and › say it: `thread` or `question`.
  final String kind;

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
            BackToThreads(onTap: onBack),
            const Spacer(),
            if (resolved case final resolved? when at == null)
              Text(resolved, style: small),
            if (at case (final index, final count)) ...[
              Text('${index + 1} of $count', style: small),
              _StepButton(
                label: 'The $kind before',
                back: true,
                onTap: () => onStep(-1),
              ),
              _StepButton(label: 'The $kind after', onTap: () => onStep(1)),
            ],
          ],
        ),
      ),
    );
  }
}

/// ‹ or › in a thread's head in the sheet (page 9's `.ps-nav .ib`): its
/// chevron on the raised ground, with its tip; [small] in the margin's
/// head (design page 14's `.mh .ib`), on no ground until hovered.
class _StepButton extends HookWidget {
  const _StepButton({
    required this.label,
    required this.onTap,
    this.back = false,
    this.small = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Whether it is ‹, its chevron turned back.
  final bool back;

  final bool small;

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
            child: Unselected(
              child: GestureDetector(
                onTap: onTap,
                child: StateFade(
                  on: hovered.value,
                  builder: (context, t, glyph) => Container(
                    width: small ? 24 : _navHeight,
                    height: small ? 24 : _navHeight,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: small
                          ? palette.hoverRaised.withValues(
                              alpha: palette.hoverRaised.a * t,
                            )
                          : Color.lerp(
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
                      color: small ? palette.ink3 : palette.ink2,
                    ),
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

/// The line over a page its agent dropped (S83): when, and the questions
/// its drop withdrew, as its line in the chat names them.
class _Dropped extends HookConsumerWidget {
  const _Dropped({required this.at, required this.view});

  /// When its agent dropped it.
  final DateTime at;

  /// The page's view, whose thread's last drop names the questions it
  /// withdrew; null until it comes.
  final AgentPageView? view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(at, now),
    );
    final withdrew =
        view?.thread
            .where((entry) => entry.kind == PageEntryKind.drop)
            .lastOrNull
            ?.opened ??
        const <String>[];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: InfoLineRow(
        glyph: Glyphs.close,
        what: 'Dropped',
        detail: withdrew.isEmpty
            ? null
            : InfoDetail.plain(
                'withdrew '
                '${withdrew.map((code) => code.toUpperCase()).join(', ')}',
              ),
        when: stampLabel(at, now),
      ),
    );
  }
}

/// A note's field, at its card's foot in the margin, or its thread's in the
/// sheet (design page 9's `.fld`): the one message box (A70), in a card's
/// look, your words in it, and the images you paste or attach, as a chat's
/// thread's box takes them, which open the note again once resolved, kept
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
            send: BoxSend.whileWritten,
            growsUp: false,
            hint: open ? 'Reply…' : 'Write here and the note opens again',
            onSend: (words, images) async {
              refusal.value = null;
              await ref
                  .read(backendProvider)
                  .writeInPageNote(page, note, words.trim(), images: images);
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
/// while it shows, as in the panel; in the sheet, [above] its head.
class _PageQuestion extends HookConsumerWidget {
  const _PageQuestion({
    required this.page,
    required this.id,
    required this.active,
    this.above,
    this.inset = false,
  });

  final PageId page;
  final DecisionId id;
  final bool active;

  /// What stands above the decision's head: the sheet's head.
  final Widget? above;

  /// Whether it stands inset on the sheet ([DecisionPane.inset]).
  final bool inset;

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
      pageStandsAt: reading.at,
      above: above,
      inset: inset,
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

/// How tall the margin's head is (design page 14's `.mh`), which a
/// review's code head matches.
const marginHead = 40.0;

/// The page's margin beside it, docked or given the window, while its
/// threads stand there (design page 9's `.margin`; L47, L57; design page
/// 14, v9's step 3; A78): its head, and under it the cards of the page's
/// open questions and threads, or the question one of them opened, the one
/// cross-fading into the other, the head with them. A review's is the same
/// margin beside its code (A101), [places] telling where its notes' lines
/// stand.
class PageMargin extends StatelessWidget {
  const PageMargin({
    super.key,
    required this.page,
    required this.shows,
    required this.active,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.pageWidth,
    required this.laidWidth,
    required this.cards,
    required this.rested,
    required this.onShowVersion,
    required this.onClose,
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

  /// Where the cards were laid out last, by their keys, and the one the
  /// pointer rests on.
  final ValueNotifier<Map<String, Rect>> cards;
  final ValueNotifier<String?> rested;

  final VoidCallback onShowVersion;

  /// Puts the margin away, as its head's × does.
  final VoidCallback onClose;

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
      // Its line over what it holds, which the head and a question shown
      // whole would otherwise cover (L102).
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            left: BorderSide(color: palette.line),
          ),
        ),
        child: ColoredBox(
          color: palette.surface,
          // Laid out once at the width it rests at, as the page is (L45),
          // while the margin narrows or widens with the panel around it.
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: laidWidth,
              maxWidth: laidWidth,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: motion.medium,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.reverseCurve,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: switch (shows) {
                      // Under the head, the decision's own header without its ‹.
                      PageQuestionShows(:final question) => Padding(
                        key: ValueKey(shows),
                        padding: const EdgeInsets.only(top: marginHead),
                        child: ColoredBox(
                          color: palette.page,
                          child: _PageQuestion(
                            page: page,
                            id: question,
                            active: active,
                          ),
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
                        rested: rested,
                        onShowVersion: onShowVersion,
                        composer: composer,
                      ),
                    },
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    right: 0,
                    height: marginHead,
                    child: _MarginHead(
                      page: page,
                      shows: shows,
                      onClose: onClose,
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

/// The margin's head (design page 14's `.mh`), on the surface with its line
/// under it: over the cards, Threads and how many questions and threads
/// they are, and ×, which puts the margin away, back to the page; over a
/// question, ‹
/// Threads, back to the cards, which it is of the page's open questions in
/// page order, as `1 of 2`, ‹ and › to the one before and the one after,
/// round from the last to the first, and ×. The one cross-fades into the
/// other.
class _MarginHead extends ConsumerWidget {
  const _MarginHead({
    required this.page,
    required this.shows,
    required this.onClose,
  });

  final PageId page;
  final PageShows shows;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final panel = ref.read(sidePanelProvider.notifier);
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      ref.watch(pageReadingProvider(page)),
    );
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    // It says where it goes, up to the page (navigation.md, *‹ goes up one
    // level*; A79).
    const closing = 'Back to the page';
    final close = Tooltip(
      message: closing,
      child: IconButtonGhost(
        glyph: Glyphs.x,
        label: closing,
        color: palette.ink3,
        onPressed: onClose,
      ),
    );
    final Widget parts;
    if (shows case PageQuestionShows(:final question)) {
      final open = [for (final each in questions) each.id];
      final at = open.indexOf(question);
      void step(int by) =>
          panel.showOnPage(PageQuestionShows(open[(at + by) % open.length]));
      parts = Row(
        key: const ValueKey('question'),
        spacing: 6,
        children: [
          BackToThreads(onTap: () => panel.focusOnPage(const PageList())),
          const Spacer(),
          if (at >= 0) ...[
            Text('${at + 1} of ${open.length}', style: small),
            _StepButton(
              label: 'The question before',
              back: true,
              small: true,
              onTap: () => step(-1),
            ),
            _StepButton(
              label: 'The question after',
              small: true,
              onTap: () => step(1),
            ),
          ],
          close,
        ],
      );
    } else {
      final notes =
          ref.watch(pageViewProvider(page)).value?.notes ?? const <PageNote>[];
      final count = questions.length + notes.where((note) => note.open).length;
      parts = Row(
        key: const ValueKey('cards'),
        spacing: 6,
        children: [
          Text(
            'Threads',
            style: small.copyWith(
              fontWeight: FontWeight.w600,
              color: palette.ink,
            ),
          ),
          Text('$count', style: small),
          const Spacer(),
          close,
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: AnimatedSwitcher(
        duration: motion.medium,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.reverseCurve,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        child: parts,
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

/// What a page's pane had of its page as it went, kept with its view while
/// its chat is away, for the next pane of it to take up (L192): the version
/// it showed, its state, as far down, the colours and the layer it gave it,
/// its scrollbar and Note, and where the page last told its notes and
/// questions are.
@immutable
class _Left {
  const _Left({
    required this.version,
    required this.address,
    required this.y,
    required this.themed,
    required this.put,
    required this.ownBar,
    required this.noting,
    required this.viewport,
    required this.places,
    required this.showingNotes,
    required this.showingQuestions,
    required this.scroll,
  });

  final int version;
  final String address;
  final double y;
  final Map<String, String>? themed;
  final PageLayer? put;
  final bool ownBar;
  final bool noting;
  final Size viewport;
  final PagePlaces? places;
  final Set<String> showingNotes;
  final Set<String> showingQuestions;
  final PageScroll scroll;
}

/// The page's margin, [child], with the page's one scrollbar at its end
/// (L95): the app's own, as the chat's thread draws it, as long as the
/// page is tall and as far down as [scroll] tells, which a drag on its
/// thumb scrolls the page to ([onScrollTo]), in the page's pixels, the
/// page laid out [pageWidth] wide in the window's points. The wheel, or a
/// touchpad, over the margin scrolls the page itself ([onScrollDown]) once
/// what is under the pointer can't scroll that way, as a card's thread or
/// a question's.
///
/// With [atPage], as a question whole in the margin has its own scrollbar
/// at the margin's end, the page's stands at the page's own edge instead,
/// by the line between them and clear of the line's reach, so that each
/// stands beside what it scrolls (L109): laid out [besidePage] wider, to
/// the margin's left.
class _PageScroll extends StatefulWidget {
  const _PageScroll({
    required this.scroll,
    required this.pageWidth,
    required this.atPage,
    required this.onScrollTo,
    required this.onScrollDown,
    required this.child,
  });

  /// How much wider than the margin it is laid out, to its left, to stand
  /// the page's scrollbar at the page's edge.
  static double besidePage(bool atPage) =>
      atPage ? SideLine.reach + _PageScrollState._reach : 0;

  final ValueListenable<PageScroll> scroll;
  final double pageWidth;
  final bool atPage;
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
    final atPage = widget.atPage;
    return Listener(
      onPointerSignal: _signal,
      onPointerPanZoomUpdate: _pan,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: _PageScroll.besidePage(atPage),
            top: 0,
            right: 0,
            bottom: 0,
            child: widget.child,
          ),
          Positioned(
            left: atPage ? 0 : null,
            top: 0,
            right: atPage ? null : 0,
            bottom: 0,
            width: _reach,
            child: ScrollConfiguration(
              // Its one bar is the one below, on every platform.
              behavior: ScrollConfiguration.of(
                context,
              ).copyWith(scrollbars: false, overscroll: false),
              child: QuietScrollbar(
                controller: _bar,
                follows: true,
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

  /// How wide the bar's room is at the margin's end: the app's one
  /// scrollbar's band, which it widens in as you reach for it.
  static const _reach = QuietScrollbar.band;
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

/// The margin's cards (design page 9, *At rest*; design page 14, v9's step
/// 3 and v10's rule 3; A78): each of the page's open questions and threads,
/// a card level with its element where that shows at the page's state,
/// pushed down past the one above rather than over it, moving with the
/// page as it scrolls, and staying under the head while its element still
/// shows there; those whose element doesn't show at the page's state, or
/// is gone, at the margin's top under the head, saying their state, where
/// a click takes the page to them; and a new note's card, level with what
/// you clicked. The focused note's card shows whole, a resolved one's too;
/// every other folds to its line, and resting on one unfolds it where it
/// stands, under the pointer, by the margin's rule (threads/p9 B; A110), a
/// thread to its last reply and a question to its options or where it
/// stands, raised as it unfolds, until the pointer leaves it.
/// Resolved threads wait at the margin's foot, with the settled questions
/// (L135); a question's card that settles folds away where it stood. A
/// click on the margin around them lets the focused one go. With none, it
/// says how to pin a note.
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
    required this.rested,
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
  final ValueNotifier<String?> rested;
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

  /// The open questions carded as it last built.
  var _cardedQuestions = const <Decision>[];

  /// Each question that settled since its card showed (L135), by its id:
  /// its card as it was, folding away at the top it stood at.
  final _questionsLeaving = <DecisionId, ({Decision question, double top})>{};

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
    final ordered = notesInPageOrder(written, reading);
    final notes = [
      for (final note in ordered)
        if (note.open || note.id == focused) note,
    ];
    final resolved = [
      for (final note in ordered)
        if (!note.open && note.id != focused) note,
    ];
    final questions = questionsInPageOrder(
      ref.watch(pageQuestionsProvider(page)),
      reading,
    );
    final settled = ref.watch(pageSettledQuestionsProvider(page));
    // A question's card that leaves the open ones, settled, folds away
    // where it stood.
    final open = {for (final question in questions) question.id};
    for (final question in _cardedQuestions) {
      if (open.contains(question.id) ||
          _questionsLeaving.containsKey(question.id)) {
        continue;
      }
      _questionsLeaving[question.id] = (
        question: question,
        top: cards.value['$_questionKey${question.id.value}']?.top ?? 0,
      );
    }
    _cardedQuestions = questions;
    final questionsLeaving = {
      for (final MapEntry(:key, :value) in _questionsLeaving.entries)
        if (!open.contains(key)) key: value,
    };
    final carded = {for (final note in notes) note.id};
    final composer = widget.composer;
    final whole = composer == null && carded.contains(focused) ? focused : null;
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
    // Those whose element doesn't show at the page's state, at the top.
    final pinned = {
      for (final question in questions)
        if (!showingQuestions.contains('${question.id.value}'))
          '$_questionKey${question.id.value}',
      for (final note in notes)
        if (!showingNotes.contains(note.id)) '$_noteKey${note.id}',
    };
    // A card's element where the page shows it, in the margin's points;
    // none for one not found.
    Rect? elementOf(String key) {
      final placed = places.value;
      final scale = placed != null && placed.viewport.width > 0
          ? pageWidth / placed.viewport.width
          : 1.0;
      final rect = key.startsWith(_questionKey)
          ? placed?.questions[key.substring(_questionKey.length)]
          : placed?.notes[key.substring(_noteKey.length)];
      if (rect == null) return null;
      return Rect.fromLTRB(
        rect.left * scale,
        rect.top * scale,
        rect.right * scale,
        rect.bottom * scale,
      );
    }

    // An open question's card, as it shows among the others and as it folds
    // away once settled.
    Widget openQuestionCard(Decision question, {required bool unfolded}) =>
        switch (pageStandsOf(
          question,
          ref.watch(agentNameProvider(question.chat)),
        )) {
          (:final stands, :final after) => _QuestionCard(
            question: question,
            text: listed[question.id] ?? questionTextOf(ref, question),
            stands: stands,
            on: [
              onLineOf(
                reading.questionsOn[question.id],
                reading.nameOf(question.pageAt ?? ''),
              ),
              ?after,
            ].where((part) => part.isNotEmpty).join(' · '),
            unfolded: unfolded,
            onOpen: () => panel.showOnPage(PageQuestionShows(question.id)),
          ),
        };

    return MarginCards(
      top: marginHead + marginSide,
      elementOf: elementOf,
      levels: (places, pageWidth),
      relayout: places,
      pinned: pinned,
      composer: composer,
      rects: cards,
      resting: widget.rested,
      whole: whole == null ? null : '$_noteKey$whole',
      held: {
        for (final MapEntry(:key, :value) in leaving.entries)
          '$_noteKey$key': value.top,
        for (final MapEntry(:key, :value) in questionsLeaving.entries)
          '$_questionKey${key.value}': value.top,
      },
      onTapAround: focused == null
          ? null
          : () => panel.focusOnPage(const PageList()),
      cards: [
        for (final question in questions)
          MarginCard(
            '$_questionKey${question.id.value}',
            // Wrapped as it folds away once settled, so that it folds from
            // there.
            (resting) => Grow(
              open: true,
              grows: false,
              onGone: () {},
              child: openQuestionCard(question, unfolded: resting),
            ),
          ),
        for (final note in notes)
          if ('$_noteKey${note.id}' case final key)
            MarginCard(
              key,
              (resting) => Grow(
                open: true,
                grows: false,
                onGone: () {},
                child: _NoteCard(
                  page: page,
                  note: note,
                  // Rested on, it shows as it does focused (L116), but for
                  // its field, which waits for a click into it (L127).
                  whole: note.id == whole || resting,
                  answers: note.id == whole,
                  active: active,
                  focused: composer == null && note.id == focused,
                  raised: resting,
                  on: pinned.contains(key)
                      ? switch (noteOnOf(ref, page, note)) {
                          (:final element, :final rest) => onLineOf(
                            element,
                            rest,
                          ),
                        }
                      : null,
                  // One whose element shows is focused where the page is;
                  // one at the top takes the page to it.
                  onFocus: note.id == focused
                      ? () {}
                      : pinned.contains(key)
                      ? () => panel.showOnPage(PageNoteShows(note.id))
                      : () => panel.focusOnPage(PageNoteShows(note.id)),
                  // Folded by a click on its head, it lets its focus go,
                  // as Escape does.
                  onFold: () {
                    if (note.id == focused) {
                      panel.focusOnPage(const PageList());
                    }
                  },
                  onShowVersion: onShowVersion,
                ),
              ),
            ),
        for (final MapEntry(key: id, value: left) in questionsLeaving.entries)
          MarginCard(
            '$_questionKey${id.value}',
            (_) => Grow(
              open: false,
              grows: false,
              onGone: () {
                if (mounted) setState(() => _questionsLeaving.remove(id));
              },
              child: openQuestionCard(left.question, unfolded: false),
            ),
            rests: false,
          ),
        for (final MapEntry(key: id, value: left) in leaving.entries)
          MarginCard(
            '$_noteKey$id',
            // Wrapped as it was carded, so that it folds away from there.
            (_) => Grow(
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
            rests: false,
          ),
      ],
      empty: resolved.isNotEmpty || settled.isNotEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, marginHead + 16, 20, 0),
              child: Text(
                'Turn Note on and click anything on the page to pin a note '
                'to it, or ${primaryClickName()} it.',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  height: 1.4,
                  color: palette.ink3,
                ),
              ),
            ),
      foot: resolved.isEmpty && settled.isEmpty
          ? null
          : (maxHeight) => _ResolvedFoot(
              page: page,
              notes: resolved,
              questions: settled,
              maxHeight: maxHeight,
              onShowVersion: onShowVersion,
            ),
    );
  }
}

/// The margin's foot while the page has resolved threads or settled
/// questions (A78, L135): Resolved and how many, as the phone's list has
/// it, folded until a click opens their cards under it as the foot rises,
/// in page order ([resolvedInPageOrder]), each folded to its line and
/// muted, a question's saying what settled it, scrolling past [maxHeight];
/// a click on a thread's focuses it, whole among the others, the page
/// going to it, and on a question's shows it whole, as an open one's does
/// ([ResolvedFoot]). A question that settles while it is open opens in at
/// its place.
class _ResolvedFoot extends HookConsumerWidget {
  const _ResolvedFoot({
    required this.page,
    required this.notes,
    required this.questions,
    required this.maxHeight,
    required this.onShowVersion,
  });

  final PageId page;
  final List<PageNote> notes;
  final List<Decision> questions;
  final double maxHeight;
  final VoidCallback onShowVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final reading = ref.watch(pageReadingProvider(page));
    final fresh = useFreshQuestions(questions);
    return ResolvedFoot(
      count: notes.length + questions.length,
      maxHeight: maxHeight,
      cards: [
        for (final each in resolvedInPageOrder(notes, questions, reading))
          switch (each) {
            final Decision question => Grow(
              key: ValueKey(question.id),
              open: true,
              grows: fresh.contains(question.id),
              onGone: () {},
              child: _QuestionCard(
                question: question,
                text: questionTextOf(ref, question),
                stands: settledStandsOf(question),
                on: [
                  onLineOf(
                    reading.questionsOn[question.id],
                    reading.nameOf(question.pageAt ?? ''),
                  ),
                  ?settledTitleOf(question),
                ].join(' · '),
                onOpen: () => panel.showOnPage(PageQuestionShows(question.id)),
              ),
            ),
            final PageNote note => _NoteCard(
              key: ValueKey(note.id),
              page: page,
              note: note,
              whole: false,
              active: false,
              focused: false,
              onFocus: () => panel.showOnPage(PageNoteShows(note.id)),
              onShowVersion: onShowVersion,
            ),
            _ => throw StateError('Resolved holds notes and questions.'),
          },
      ],
    );
  }
}

/// A note's card in the margin (design page 9's `.card`): folded, the first
/// line of your note and its replies, or Waits while your words in it wait
/// for Send notes ([standsOf]), a dot before them while one is a reply you
/// haven't read, and what it's [on] at which state, when given, as a card
/// at the margin's top says it; whole, its thread: what it's on at which
/// state, your words, the agent's replies, a dot before each you hadn't
/// read as it came whole, each version that answered it, and a field to
/// answer while it [answers], as it shows rested on too, but for that field
/// (L116: one card, never a second layout; L127). Showing whole, its
/// replies are read. Focused, it stands out in
/// its ring; [raised] alone, as the pointer rests on it, its shadow rises
/// over the others, the cards below gliding down as it opens (L113). A
/// pointer down anywhere on it calls [onFocus], but on its head, whole,
/// which stays at its top as its thread scrolls: there, on the desktop, a
/// click outside Resolve folds it, calling [onFold] (L170). Folding and
/// opening, it glides to its new height as what it shows cross-fades.
class _NoteCard extends HookConsumerWidget {
  const _NoteCard({
    super.key,
    required this.page,
    required this.note,
    required this.whole,
    required this.active,
    required this.focused,
    required this.onFocus,
    required this.onShowVersion,
    this.onFold,
    this.raised = false,
    this.answers = true,
    this.on,
  });

  final PageId page;
  final PageNote note;
  final bool whole;

  /// Whether its thread shows its field, whole.
  final bool answers;

  /// Whether the pane shows: only then are its replies read.
  final bool active;

  final bool focused;
  final VoidCallback onFocus;
  final VoidCallback onShowVersion;

  /// What a click on its head, whole, does besides folding it in its
  /// margin, as letting its focus go; with none, the click does nothing.
  final VoidCallback? onFold;

  final bool raised;
  final String? on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final reading = ref.watch(pageReadingProvider(page));
    final faded = !note.open || reading.gone(note.id);
    final row = ref.watch(agentPageProvider(page));
    final replies = standsOf(note, row);
    final unread = _useReplies(ref, page, note, shows: whole, active: active);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    // On the desktop, a click on its head, whole, outside Resolve, folds
    // it, as Escape does, and it stays folded under the pointer (L170). A
    // pointer down there doesn't focus it first.
    final headDown = useRef(false);
    final onFold = this.onFold;
    final folds =
        whole && onFold != null && FormFactor.of(context) != FormFactor.phone;
    final Widget shown = whole
        ? Column(
            key: const ValueKey('whole'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Its head stays at its top as its thread scrolls, as a
              // thread's card's does (L170).
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 0),
                child: _NoteHead(
                  page: page,
                  note: note,
                  onFold: folds
                      ? () {
                          onFold();
                          MarginCards.foldCard(context);
                        }
                      : null,
                  onFoldDown: () => headDown.value = true,
                ),
              ),
              Flexible(
                // It opens at its foot, its newest reply in sight, and
                // follows what comes in there (L69; L171).
                child: FollowsFoot(
                  entries: note.thread.length,
                  opensAtFoot: true,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: _CardThread(
                    page: page,
                    note: note,
                    unread: unread,
                    onShowVersion: onShowVersion,
                    headed: false,
                  ),
                ),
              ),
              // Rested on alone, it waits for a click into the thread,
              // then opens in under it (L127).
              // A finding's thread is its reviewer's, read-only (S131).
              Fold(
                fades: true,
                child: answers && !note.finding
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
                        child: _NoteField(
                          page: page,
                          note: note.id,
                          open: note.open,
                        ),
                      )
                    : null,
              ),
            ],
          )
        : Padding(
            key: const ValueKey('folded'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: MessageLine(
                        note.words,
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
                      _Replies(replies, unread: note.unread, style: small),
                  ],
                ),
                if (on case final on?)
                  Text(
                    on,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
              ],
            ),
          );
    return Semantics(
      container: true,
      label: threadLabelOf(note, noteOnOf(ref, page, note).element),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          if (headDown.value) {
            headDown.value = false;
            return;
          }
          onFocus();
        },
        child: MouseRegion(
          cursor: whole ? MouseCursor.defer : SystemMouseCursors.click,
          child: CardGround(
            focused: focused,
            raised: raised,
            // Whole, its thread scrolls in the room the margin gives it.
            child: CardShift(child: shown),
          ),
        ),
      ),
    );
  }
}

/// A note's head in its thread (design page 9, *A thread focused*): what
/// it's on at which state, and when, with Resolve while it is open
/// ([_Resolve]). With [onFold], a click on it outside Resolve folds its
/// card ([FoldingHead]; L170), a pointer down there telling [onFoldDown].
class _NoteHead extends HookConsumerWidget {
  const _NoteHead({
    super.key,
    required this.page,
    required this.note,
    this.onFold,
    this.onFoldDown,
  });

  final PageId page;
  final PageNote note;
  final VoidCallback? onFold;
  final VoidCallback? onFoldDown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = note.first.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelChanges(at, now),
    );
    return FoldingHead(
      onFold: onFold,
      onDown: onFoldDown ?? () {},
      child: Row(
        spacing: 6,
        children: [
          Expanded(
            child: switch (noteOnOf(ref, page, note)) {
              (:final element, :final rest) => CardOn(
                element: element,
                rest: [
                  if (rest.isNotEmpty) rest,
                  stampLabel(at, now),
                ].join(' · '),
              ),
            },
          ),
          // Its action, as an item's are: the thread shows only rested
          // on, clicked or tapped (shell.md, *An item's actions are
          // icons*; L117).
          if (note.open && !note.finding)
            OwnClick(
              child: _Resolve(page: page, note: note.id),
            ),
        ],
      ),
    );
  }
}

/// A note's thread in its card (design page 9, *A thread focused*, How it
/// behaves 2): what it's on at which state, and when, with Resolve while
/// it is open ([_Resolve]); your note and what
/// you wrote since, each dimmed while it waits for Send notes, saying so,
/// with Delete ([WaitingToSend]; S81), then while it is Queued for its
/// agent (L96), a write deleted folding away; its
/// agent's replies, each with its face, its name and
/// when, and a dot before each [unread] names; and each version that
/// answered it, and what resolved it. Not [headed], it leaves out its
/// head, what it's on ([_NoteHead]), which its card keeps over it as it
/// scrolls (L170).
class _CardThread extends HookConsumerWidget {
  const _CardThread({
    required this.page,
    required this.note,
    required this.unread,
    required this.onShowVersion,
    this.headed = true,
  });

  final PageId page;
  final PageNote note;

  /// The replies a dot marks, as ones you hadn't read as it came whole.
  final Set<String> unread;

  final VoidCallback onShowVersion;
  final bool headed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = ref.read(sidePanelProvider.notifier);
    final row = ref.watch(agentPageProvider(page));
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
    // A finding's reviewer, by its name in the team of the chat whose page
    // it is (S131), and its unit, by its lines' path.
    final reviewer = switch (note.first) {
      PageEntry(kind: PageEntryKind.finding, :final by?) => ref.watch(
        chatsProvider.select((chats) {
          final members = chat?.members ?? const <Member>[];
          final member = members.where((each) => each.name == by).firstOrNull;
          return chats.value
              ?.where((each) => each.id == member?.chat)
              .firstOrNull;
        }),
      ),
      _ => null,
    };
    final unit = !note.finding
        ? null
        : ref.watch(
            reviewProvider(page).select(
              (review) =>
                  review.value?.unitOf(note.path.split('/').first)?.status,
            ),
          );
    bool queued(PageEntry entry) =>
        entry.yours && (row?.queued(entryNumberOf(entry.id)) ?? false);
    // Yours queued one after another share one line, under the last.
    final sharing = {
      for (var at = 0; at + 1 < entries.length; at++)
        if (queued(entries[at]) && queued(entries[at + 1])) entries[at],
    };
    // What comes in opens in at its end, as in the chat's thread
    // (motion.md, *The thread*; L69).
    return GlideColumn(
      gap: 8,
      children: [
        if (headed)
          _NoteHead(key: const ValueKey('on'), page: page, note: note),
        // Each by its own, so that a write deleted leaves alone.
        for (final entry in entries)
          KeyedSubtree(
            key: ValueKey((entry.kind, entry.id, entry.at)),
            child: switch (entry.kind) {
              // Waiting for Send notes, dimmed, saying so, with Delete
              // (S81).
              PageEntryKind.note || PageEntryKind.write => WaitingToSend(
                waits: row?.waits(entryNumberOf(entry.id)) ?? false,
                // Then Queued until its agent is given it (L96).
                queued: queued(entry) ? queuedLabel(chat) : null,
                saysQueued: !sharing.contains(entry),
                onDelete: () => unawaited(_deleteIn(ref, page, entry.id)),
                // Its words back in the box, in their bubble's place, with
                // its images (S136).
                edit: switch (entry.id) {
                  final id? => (
                    draft: ('page note edit', page, id),
                    words: entry.words ?? '',
                    images: switch (row?.chat) {
                      final chat? => () => keptImagesOf(
                        ref.read(backendProvider),
                        chat,
                        entry.images,
                      ),
                      // Never while it waits, which its row says.
                      null => null,
                    },
                    keep: (words, images) => ref
                        .read(backendProvider)
                        .editPageNote(page, id, words, images: images),
                    shows: (box) => box,
                  ),
                  null => null,
                },
                // As a message of yours in a chat's thread is drawn, its
                // images under its words (S84; AGENTS.md, Code: one core),
                // read once its row names the chat that keeps them.
                child: BubbleView(
                  chat: row?.chat,
                  bubble: Bubble([
                    YourMessage(
                      id: entry.id ?? '',
                      at: entry.at,
                      text: entry.words ?? '',
                      images: entry.images,
                    ),
                  ]),
                  now: now,
                  look: BubbleLook.note,
                ),
              ),
              PageEntryKind.reply => AgentNote(
                chat: chat,
                at: entry.at,
                now: now,
                unread: unread.contains(entry.id),
                child: DecisionText(entry.words ?? ''),
              ),
              // A finding resolves as its unit passes, or once a later
              // round came (S131).
              PageEntryKind.resolve => InfoLineRow(
                glyph: Glyphs.check,
                what: switch ((note.first, unit)) {
                  (_, UnitStatus.passed) => 'Passed',
                  (PageEntry(kind: PageEntryKind.finding, :final round?), _?) =>
                    'Fixed in round ${round + 1}',
                  _ => 'Resolved',
                },
              ),
              // A unit's reviewer's finding (S131): its name and round
              // over its words, its face its chat's in the team.
              PageEntryKind.finding => AgentNote(
                chat: reviewer,
                name: entry.by,
                detail: switch (entry.round) {
                  final round? => 'round $round',
                  null => null,
                },
                at: entry.at,
                now: now,
                child: DecisionText(entry.words ?? ''),
              ),
              // Your reads join no thread, and its view's keeps no
              // delete, no send and no edit ([AgentPageView.gained]).
              // A drop, a coming back, a move or a review's commit is the
              // page's, no note's.
              PageEntryKind.read ||
              PageEntryKind.delete ||
              PageEntryKind.send ||
              PageEntryKind.edit ||
              PageEntryKind.drop ||
              PageEntryKind.commit ||
              PageEntryKind.back ||
              PageEntryKind.move => const SizedBox.shrink(),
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
/// at which state, and the field, with Send, which says whom the note goes
/// to, as a locked decision's box does (navigation/p6 A), which takes the
/// images you paste or attach, as a chat's does, wherever the note goes;
/// what the note goes to, when it goes to a question, and why the last
/// didn't go, when it didn't. Enter sends on the desktop, as the decision's
/// field does, and Escape closes it.
class NewNoteCard extends StatelessWidget {
  const NewNoteCard({
    super.key,
    required this.page,
    required this.agent,
    required this.element,
    required this.name,
    this.onQuestion,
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

  /// The name the agent of the chat that holds the page goes by
  /// ([agentNameProvider]), which its notes go to; null until the window
  /// has the page.
  final String? agent;

  /// What it notes on, as `On “…”` says it: the element clicked, or a
  /// review's file and lines (A101).
  final String element;

  /// The name of the state it notes at; none for a review's lines.
  final String? name;

  /// The question its note goes to, its element holding the one clicked.
  final Decision? onQuestion;

  final FocusNode focus;
  final String? refusal;

  /// Whether what it holds can go now.
  final bool Function() ready;

  /// Sends the note's words, with the images they carry, throwing what
  /// didn't go.
  final Future<void> Function(String words, List<YourImage> images) onSend;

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
        CardOn(element: element, rest: name),
        // The one message box (A70), its words kept for the page.
        MessageBox(
          draft: newNoteDraft(page),
          look: BoxLook.card,
          send: BoxSend.whileWritten,
          growsUp: false,
          focus: focus,
          hint: switch (agent) {
            final agent? => 'Write a note for $agent',
            null => 'Write a note',
          },
          ready: ready,
          onSend: onSend,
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
            ? CardGround(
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
/// and its question, where it stands, and what it's on at which state,
/// muted once settled, as a resolved thread's card is (L135); a click opens
/// it whole in the margin. [unfolded], as the pointer rests on
/// it, it opens down to its options, or where it stands once answered,
/// raised ([_questionMore]; design page 14's v10, rule 3), the cards below
/// gliding down as it opens (L113).
class _QuestionCard extends ConsumerWidget {
  const _QuestionCard({
    required this.question,
    required this.text,
    required this.stands,
    required this.on,
    required this.onOpen,
    this.unfolded = false,
  });

  final Decision question;
  final String text;

  /// Where it stands, beside its title ([pageStandsOf]).
  final String stands;
  final String on;
  final VoidCallback onOpen;
  final bool unfolded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final more = _questionMore(
      question,
      ref.watch(decisionViewProvider(question.id)).value,
      ref.watch(agentNameProvider(question.chat)),
      palette,
    );
    final card = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Unselected(
        joins: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: CardGround(
            focused: false,
            raised: unfolded && more != null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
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
                            // Muted once it waits on its agent (round 2's
                            // `.ico.dim`), and once settled.
                            Glyph(
                              Glyphs.decide,
                              size: 13,
                              color:
                                  question.onAgent ||
                                      question.answerWaits ||
                                      !question.open
                                  ? palette.ink3
                                  : palette.accent,
                            ),
                            Expanded(
                              child: MessageLine(
                                text,
                                lead: '${question.codeLabel} · ',
                                style: TextStyle(
                                  fontSize: FontSizes.s,
                                  height: 1.45,
                                  fontWeight: FontWeight.w500,
                                  color: question.open
                                      ? palette.ink
                                      : palette.ink3,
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
                Fold(child: unfolded ? more : null),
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

/// What a page's [question] card unfolds to as you rest on it (design page
/// 14's v10, rule 3), with its version's [view]: while it waits on you,
/// its options, each by its letter and title, the recommended one's bold
/// with `recommended` after it; once you answered it, what you answered,
/// and that it waits on its agent, called [agent], to settle it; with a
/// note of yours alone, whom it waits on. Nothing for a check waiting on
/// you, whose answer its card says, nor while its view hasn't come.
Widget? _questionMore(
  Decision question,
  DecisionView? view,
  String agent,
  Palette palette,
) {
  final text = TextStyle(
    fontSize: FontSizes.s,
    height: 1.45,
    color: palette.ink,
  );
  final by = TextStyle(
    fontSize: FontSizes.xs,
    height: 1.35,
    color: palette.ink3,
  );
  const bold = TextStyle(fontWeight: FontWeight.w600);
  final List<Widget> lines;
  if (question.onAgent || question.answerWaits) {
    final answered = question.answered;
    lines = [
      if (answered != null && question.kind == DecisionKind.check)
        Text('You ${question.checkAnswer.youGave}.', style: text)
      else if (answered != null)
        Text.rich(
          TextSpan(
            style: text,
            children: [
              const TextSpan(text: 'You answered '),
              TextSpan(
                text: answered.isEmpty
                    ? 'none'
                    : [
                        for (final option in answered)
                          '${option.id} · ${option.title}',
                      ].join(', '),
                style: bold,
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
      Text(
        question.answerWaits
            ? 'Waits for Send notes.'
            : answered == null
            ? 'Waits on $agent.'
            : 'Waits on $agent to settle it.',
        style: by,
      ),
    ];
  } else {
    final options = [
      for (final block in view?.blocks ?? const <DecisionBlock>[])
        if (block.title case final title?) (block, title),
    ];
    if (question.kind == DecisionKind.check || options.isEmpty) return null;
    lines = [
      for (final (option, title) in options)
        Text.rich(
          TextSpan(
            style: text,
            children: [
              // Its title as its bubble reads it (A69).
              TextSpan(
                style: option.recommended ? bold : null,
                children: [
                  TextSpan(text: '${option.id} · '),
                  ...messageLineSpans(
                    title,
                    palette: palette,
                    fontSize: FontSizes.s,
                    first: false,
                  ),
                ],
              ),
              if (option.recommended) const TextSpan(text: ' · recommended'),
            ],
          ),
        ),
    ];
  }
  return Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: lines,
    ),
  );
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
/// and the margin starts [marginLeft] in. A new [moment], as a pick takes
/// the page to an option's state, brings it in anew, from nothing (asks/p1
/// n3).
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
    this.moment = 0,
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

  /// The moment it stands for: each new one brings it in anew.
  final int moment;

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
    // A new moment's line comes in from nothing, where it stands.
    if (card != null && widget.moment != oldWidget.moment) {
      _shown = card;
      _was = null;
      _glide.value = 1;
      unawaited(_fade.forward(from: 0));
      return;
    }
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

  /// How tall a question's header is in the margin ([DecisionHeader]).
  static const _questionHeader = 40.0;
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
    } else {
      final rect = card.startsWith(_noteKey)
          ? placed?.notes[card.substring(_noteKey.length)]
          : card.startsWith(_wholeKey)
          ? placed?.questions[card.substring(_wholeKey.length)]
          : placed?.questions[card.substring(_questionKey.length)];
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
        sheet.right - SheetSizes.side,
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
    // A question whole goes from its header's middle, under the margin's
    // head.
    final from = card.startsWith(_wholeKey)
        ? Rect.fromLTWH(
            marginSide,
            marginHead + _questionHeader / 2 - _firstLine,
            0,
            0,
          )
        : line.cards.value[card];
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
    final (:from, to: end, :rising) = line;
    // From the margin, it stays inside the page's view, under the panel's
    // bars: an element scrolled past the view's top or foot is met at that
    // edge (L109).
    final to = rising
        ? end
        : Offset(end.dx, clampDouble(end.dy, 0, size.height));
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
