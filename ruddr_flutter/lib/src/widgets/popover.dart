import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'control.dart';
import 'escape_order.dart';
import 'floating.dart';
import 'fold.dart' show Fold;
import 'glyph.dart';
import 'held_here.dart';
import 'hover_rest.dart';
import 'key_stops.dart' show KeysWithin;
import 'lent_keys.dart';
import 'menu_keys.dart';
import 'on_top.dart';
import 'pointer_gate.dart';
import 'scrolled_in.dart';
import 'state_fade.dart';
import 'swiped_back.dart';
import 'system_bars.dart';
import 'tip.dart';
import 'touch_target.dart';
import 'under_sheet.dart';
import 'wheel_glide.dart';
import 'whole_line.dart';
import 'whole_pixels.dart';
import 'zoom.dart' show inShortWindow;

/// What floats under the control that opened it, such as a chip's menu,
/// kept above the keyboard and the system's bar at the screen's foot. It
/// grows from that control and folds back into it (motion.md), or, over a
/// bar, rises from behind it and sinks back ([rises]), and a tap elsewhere
/// or Escape closes it. It leaves the focus where it was, so the
/// composer keeps it while a header chip's menu is open (the shell page,
/// new), and its items take the keyboard all the same ([MenuKeys]).
///
/// On the phone it is a sheet instead, a route of its own, so that a screen
/// reader reads only it while it's open, not what is under its scrim. It
/// rises from the screen's foot over the scrim, standing on the keyboard
/// when one is up, and goes back down as it closes: on a tap outside it, a
/// swipe down, which it follows, Back or Escape. A menu that scrolls hands
/// it a pull past its top. One that needs more room than it has stops 72 px
/// under the system's bar, where the control that opened it stays in sight.
///
/// Being a route of its own, the sheet's panel comes again a frame after the
/// control that opened it does: a panel that changes while it's open reads
/// what it shows itself, as the new chat's menus do. It outlives that control
/// too, as Home's foot as the server goes out of reach, or a row whose chat
/// goes from the list: it stands as it last showed until you close it, or the
/// screen it's over goes (loading.md, *Out of reach*; A570). So what its
/// panel does, it does by what it's given and by its own reads, never by the
/// control's.
class Popover extends StatefulWidget {
  const Popover({
    super.key,
    required this.anchor,
    required this.panel,
    this.gap = 6,
    this.outdent = 0,
    this.openOn,
    this.closeOn,
    this.asks,
    this.over = false,
    this.overLeft = false,
    this.rises = false,
    this.toEnd = false,
    this.orAbove = true,
    this.needs,
    this.sheetWidth,
    this.openAtStart = false,
    this.hover = false,
    this.hoversByKeys = false,
    this.opensOnRest,
    this.dialog = false,
    this.floats = false,
    this.toTop = false,
    this.onOpen,
    this.onGone,
  }) : assert(
         !rises || over,
         'It rises from behind the control it floats over.',
       );

  /// How far under the window's top a sheet floats ([sheetWidth]), as
  /// What's new does (design page 13's `.wn`).
  static const sheetTop = 84.0;

  /// The room a sheet leaves under it at the least, as it scrolls.
  static const sheetFoot = 24.0;

  /// Whether it floats under the control with its right edge on the
  /// control's, rather than its left, as under Reopen near the window's
  /// end: it grows from its top right corner then, and folds back into it.
  final bool toEnd;

  /// Whether, needing more room than there is under the control, it floats
  /// over it instead, where there is more, as a unit's card over its bar
  /// near the window's foot (L166): it grows from its foot then. Every one
  /// does unless it says otherwise, so that it reads whole wherever its
  /// control stands, as a project's menu from its row at the rail's foot
  /// (L708). A menu at the pointer ([RightClickMenu]) always does, standing
  /// at it ([FloatBelow.atPointer]; L512). One that types in its control
  /// drops under it alone, as a model's search does on the desktop
  /// (picker.md, *Model*), rather than turning over as what it lists narrows.
  final bool orAbove;

  /// The room it takes its side by with [orAbove], as it stands at its
  /// tallest, for one that grows while it's open, as Ask an agent's sheet
  /// with its New chat's card: it keeps the side it opened on, whatever it
  /// holds meanwhile. Null for one that stands as tall as it opened.
  final double? needs;

  /// Whether, on the desktop, it floats as a sheet instead, [sheetWidth]
  /// wide (app.css's `.sheet` over its `.scrim`): across the window's
  /// middle, [sheetTop] under its top, over the scrim, no taller than the
  /// window leaves it, as What's new does. It comes down at its full size
  /// from above the window's top to its place, in [Motion.long], as the
  /// scrim fades in, and goes back up as it closes, in [Motion.medium], as
  /// the scrim fades out: the shortest way to its place (corners/p2 A;
  /// motion.md). Nothing of it scales or fades. It is the window's,
  /// not the control's place's: it moves, hears and closes whatever covers
  /// the control, as a page given the window covers the rail
  /// (L98). On the phone it is the phone's sheet, as any popover is.
  final double? sheetWidth;

  /// Whether it is open as it comes: on the desktop at its end as it first
  /// shows, with no growth, so that it shows as the window does, as What's
  /// new after a Reopen fades in with the window; a sheet over the window
  /// enters the frame after the first, which the tree's building keeps it
  /// from. On the phone, its sheet rises as it comes.
  final bool openAtStart;

  /// Whether it opens as the pointer rests on the control, and closes once
  /// it has left both the control and what floats, by the one rule of what
  /// a hover opens ([HoverRest]; design page 13: resting on a golden Reopen
  /// lists what it brings). A control that takes its toggle opens it on a
  /// click or a tap too; a click after a rest keeps what the rest opened.
  final bool hover;

  /// Whether the keyboard on the control is a rest there too, where it opens on
  /// one ([hover]): after the same wait, and closing as the keyboard goes on
  /// ([KeysWithin]).
  final bool hoversByKeys;

  /// Whether a rest opens it now, asked as the pointer has rested, where it
  /// opens on one ([hover]): not while it has nothing to show, or what the
  /// control's click opened stands. A rest opens it at any time unless given.
  final ValueGetter<bool>? opensOnRest;

  /// Uses dialog semantics for a confirmation that floats by its control.
  final bool dialog;

  /// Whether it floats under the control on the phone too, rather than
  /// rising as the phone's sheet, a menu's sizes and all, as an agent's
  /// card's models drop down under its search (picker.md, *Model*): a sheet
  /// over the field would hide what you type in it.
  final bool floats;

  /// Whether, as the phone's sheet, it stands as tall as what it holds
  /// needs up to the screen's top under the system's bar, rather than up to
  /// Material's gap, as New team's does for its members (agents.md, *New
  /// team is a sheet*), what scrolls in it scrolling there.
  final bool toTop;

  /// Tells as it opens, and as it closes.
  final ValueChanged<bool>? onOpen;

  /// Told once it has closed whole, after its close's last frame: what it
  /// showed goes then, never as it starts to close, so that it goes away
  /// whole (A241, round 4).
  final VoidCallback? onGone;

  /// The control, given what opens and closes the popover.
  final Widget Function(BuildContext context, VoidCallback toggle) anchor;

  /// What floats, given what closes it.
  final Widget Function(BuildContext context, VoidCallback close) panel;

  /// The room between the control and what floats under it.
  final double gap;

  /// How far left of the control's left edge what floats under it stands,
  /// as the agent's card stands out from its avatar (design page 12); or,
  /// floating over it ([over]), how far right of the control's right edge,
  /// as the staged list stands past its tab (design page 22).
  final double outdent;

  /// Whether it floats over the control instead, its right edge on the
  /// control's, as from a control at the window's foot such as the
  /// composer's: it grows from there and folds back into it, and keeps
  /// under the system's bar at the screen's top.
  final bool over;

  /// Whether, floating over the control, its left edge is on the control's
  /// instead, as over the status bar's figures at its left end: it grows
  /// from its bottom left corner then, and folds back into it, unless it
  /// [rises].
  final bool overLeft;

  /// Whether, floating over the control ([over]), it rises from behind the
  /// control's top edge at its full size, rather than growing from its
  /// corner, and sinks back behind it as it closes, in [Motion.long] and
  /// [Motion.medium]: nothing of it shows under that edge, so it comes out
  /// of what the control stands in, as Providers and This PC come out of the
  /// status bar (panels/p1 A; motion.md). Nothing of it scales or fades.
  final bool rises;

  /// What opens it when it changes, as something asks you what the control
  /// sets.
  final Object? openOn;

  /// What closes it when it changes, as the rail's view going to Projects
  /// closes the list's filter, which leaves with its button (L512).
  final Object? closeOn;

  /// What opens it as it asks ([PopoverAsks.ask]): from outside a build, as
  /// a menu's item asks from its tap, at once, so that it stands whole the
  /// next frame under reduced motion, where [openOn] opens it after the
  /// frame that asks; from a build, after that frame.
  final PopoverAsks? asks;

  /// Whether [context] is in a popover's sheet, as on the phone, whose panel
  /// spans the screen and stands on its foot.
  static bool inSheet(BuildContext context) => _Sheet.of(context) != null;

  /// Whether [context] takes the phone's sheets' sizes ([SheetSizes]): in a
  /// popover's sheet, or under [SheetSized] outside one.
  static bool sheetSized(BuildContext context) =>
      inSheet(context) || SheetSized.of(context);

  /// The scroll for what scrolls in the phone's sheet [context] is in, which
  /// hands the sheet a pull down past its top, as a menu's items take it;
  /// null outside a sheet.
  static ScrollController? scrollOf(BuildContext context) =>
      _Sheet.of(context)?.scroll;

  /// What moves the phone's sheet [context] is in, for the [SheetScroll] of
  /// another view that scrolls in it, as Licences beside Changes; null
  /// outside a sheet.
  static SheetMoves? movesOf(BuildContext context) => _Sheet.of(context)?.route;

  /// Grows the phone's sheet [context] is in to the screen's top, under the
  /// system's bar, its grab still on top, as Changes' All changes does; it
  /// stays so until it goes back down. Nothing outside a sheet.
  static void growSheet(BuildContext context) =>
      _Sheet.of(context)?.route!._grow();

  /// [child], which floats from [context] on its own, as a selection's menu
  /// does, held by each popover [context] is in, as This PC, so that a
  /// press on it closes none of them.
  static Widget holding(BuildContext context, Widget child) =>
      _Within.hold(_Within.of(context), child);

  /// Whether [context] stands in what a popover floats, or in what holds
  /// popovers as one does ([PopoversWithin]).
  static bool holds(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Within>() != null;

  @override
  State<Popover> createState() => _PopoverState();
}

/// Asks a [Popover] to open, at once from outside a build
/// ([Popover.asks]), as Role… in a chat's menu asks for its menu.
class PopoverAsks extends ChangeNotifier {
  /// Opens the popover that listens, unless it's open.
  void ask() {
    _closes = false;
    notifyListeners();
  }

  /// Closes the popover that listens, at once, if it's open, from outside a
  /// build: before what a key opens in its place, so that that one borrows
  /// the keys from where they were (L699). One that a rest was about to open
  /// ([Popover.hover]) doesn't.
  void close() {
    _closes = true;
    notifyListeners();
  }

  /// Whether the last word was to close.
  var _closes = false;
}

class _PopoverState extends State<Popover> implements TickerProvider {
  final _portal = OverlayPortalController();
  final _panelKey = GlobalKey();

  /// The window sheet or anchored menu while it shows. Its own overlay
  /// entry can silence the view containing its control for screen readers.
  final _entry = FloatingEntry();

  /// What ticks its growth, and what tells whether it may.
  Ticker? _ticker;
  ValueListenable<TickerModeData>? _tickerMode;
  late final _growth = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (!status.isDismissed) return;
      // Its close ended: nothing of its travel is left for the next.
      _travel.height = null;
      _hide();
    });
  late final _growing = Motion.curved(_growth);

  /// How far a sheet over the window travels on its way down or back up
  /// ([_DownFromTop]): set by each motion that sets off from rest, and
  /// cleared once its close has ended.
  final _travel = _Travel();

  /// What floats takes input, clicks and taps through its gate and keys
  /// through its keyboard, from its opening until its close's first frame,
  /// and none after it: what shows on as it goes takes nothing, so that
  /// nothing in it acts twice, as Start the team clicked again as its sheet
  /// went started a second team (A241, round 5). The phone's sheet holds
  /// it in its own route ([_SheetRoute]).
  final _takes = PointerGate();
  final _keys = FocusNode(
    debugLabel: 'Popover',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// The phone's sheet while it shows: rising, risen, or going back down.
  _SheetRoute? _sheet;

  /// The keys, lent to it while it's open by what had them as it opened.
  late final _lent = LentKeys(within: () => _keys);

  /// The keyboard in the menu it floats.
  final _menu = MenuKeys();

  /// Leaves [EscapeOrder], [HeldHere] and the menus open ([MenuKeys]), which
  /// it joins while it is open; null while it isn't in them.
  VoidCallback? _leaveEscapes;

  /// Whether it shows as the phone's sheet.
  var _asSheet = false;

  var _motion = Motion.full;

  /// The popovers whose panels it stands in, outermost first ([_Within]).
  var _within = const <Object>[];

  /// Where its control stands, which the phone's sheet goes with once the
  /// control has gone.
  late OpenedFrom _from;

  /// Whether it has opened as it came ([Popover.openAtStart]).
  var _started = false;

  /// Whether it last told [Popover.onOpen] it is open.
  var _toldOpen = false;

  /// Opens a popover that [Popover.hover] opens once the pointer rests on
  /// the control, and closes it once the pointer has left the control and
  /// what floats.
  late final _rests = HoverRest<Object>(
    onRest: (_) {
      if (!_open && (widget.opensOnRest?.call() ?? true)) _show(rested: true);
    },
    onLeave: _close,
  );

  /// Whether a rest opened it ([Popover.hover]), and no click on its
  /// control has since: that click keeps it open, rather than closing
  /// what the rest showed, and the next closes it (L422).
  var _rested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = Motion.of(context);
    _within = _Within.of(context);
    _from = OpenedFrom.of(context);
    _asSheet = FormFactor.of(context) == FormFactor.phone && !widget.floats;
    _time();
    _followTickerMode();
    // A panel built apart from its control takes its themes again as they
    // change.
    DefaultTextStyle.of(context);
    _entry.rebuild();
    // Built by the ask it opens on, as a row's menu on its first
    // right-click ([AskedFor]): it opens in the frame it's built in, as it
    // grows from there; a sheet's route, which can't be pushed while the
    // tree is built, after that frame.
    if (!_started && _BuiltByAsk.take(context, widget.openOn)) {
      _started = true;
      if (_asSheet) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_open) _show();
        });
      } else {
        _show();
      }
    }
    if (widget.openAtStart && !_started) {
      _started = true;
      if (_asSheet) {
        // A route can't be pushed while the tree is built.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_open) _show();
        });
      } else {
        // At its end as it first shows: nothing to build here but that.
        _lent.borrow();
        _growth.value = 1;
        _float();
        _joinEscapes();
        _tell(true);
      }
    }
  }

  /// How long it grows and folds back, or rises and sinks ([Popover.rises]),
  /// or as the sheet over the window comes down and goes back up.
  void _time() {
    final whole = widget.rises || _overWindow;
    _growth
      ..duration = whole ? _motion.long : _motion.short
      ..reverseDuration = whole ? _motion.medium : null;
  }

  @override
  Ticker createTicker(TickerCallback onTick) {
    final ticker = _ticker = Ticker(
      onTick,
      debugLabel: 'created by ${describeIdentity(this)}',
    );
    _muteTicker();
    return ticker;
  }

  /// Whether it floats as the sheet over the window.
  bool get _overWindow => widget.sheetWidth != null && !_asSheet;

  /// The phone's sheets have their own route. Hover cards and suggestions
  /// stay in their control's portal and leave its view readable.
  bool get _usesEntry =>
      _overWindow || !_asSheet && !widget.hover && !widget.floats;

  /// Has its growth tick as what floats may move: a menu as its control
  /// may, which a cover stills, and the sheet over the window as the window
  /// may, whatever covers its control.
  void _followTickerMode() {
    final mode = _overWindow ? null : TickerMode.getValuesNotifier(context);
    if (!identical(mode, _tickerMode)) {
      _tickerMode?.removeListener(_muteTicker);
      _tickerMode = mode?..addListener(_muteTicker);
    }
    _muteTicker();
  }

  void _muteTicker() {
    final mode = _tickerMode?.value ?? TickerModeData.fallback;
    _ticker
      ?..muted = !mode.enabled
      ..forceFrames = mode.forceFrames;
  }

  /// Whether what floats shows.
  bool get _floats => _usesEntry ? _entry.isShowing : _portal.isShowing;

  /// Shows what floats. An entry enters the overlay after the frame if the
  /// tree is being built.
  void _float() {
    if (!_usesEntry) return _portal.show();
    // A control can use its portal on the frame it opens during build.
    // The overlay takes the same panel after it is free to insert an entry.
    if (!_overWindow &&
        !_entry.isShowing &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      _portal.show();
    }
    _entry.show(
      context,
      (context) {
        final target = this.context.findRenderObject();
        return FloatingRouteSemantics(
          dialog: _overWindow || widget.dialog,
          child: _overWindow
              ? _sheetOver(context, width: widget.sheetWidth!)
              : FloatingAt.control(
                  target: target is RenderBox ? target : null,
                  place: _place(
                    context,
                    atPointer: _AtPointer.of(this.context),
                  ),
                  margin: widget.over ? 0 : 8,
                  rises: widget.rises,
                  growth: _growing,
                  child: _anchoredPanel(context),
                ),
        );
      },
      onInsert: () {
        if (_portal.isShowing) _portal.hide();
      },
    );
  }

  /// Puts what floats away.
  void _sink() {
    if (_portal.isShowing) _portal.hide();
    _entry.hide();
  }

  /// Tells [Popover.onOpen] it opened or closed, after this frame when the
  /// tree is being built, as it is when it opens as it comes.
  void _tell(bool open) {
    if (_toldOpen == open) return;
    _toldOpen = open;
    final onOpen = widget.onOpen;
    if (onOpen == null) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onOpen(open));
    } else {
      onOpen(open);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.asks?.addListener(_asked);
  }

  /// [Popover.asks] asked: it opens at once, or after this frame while the
  /// tree is being built, as a route can't be pushed then.
  void _asked() {
    if (!mounted) return;
    if (widget.asks!._closes) {
      // One the pointer or the keyboard still waits for opens no more.
      _rests.cancel();
      return _close();
    }
    if (_open) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_open) _show();
      });
    } else {
      _show();
    }
  }

  @override
  void didUpdateWidget(Popover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.asks != oldWidget.asks) {
      oldWidget.asks?.removeListener(_asked);
      widget.asks?.addListener(_asked);
    }
    _time();
    _followTickerMode();
    _entry.rebuild();
    if (widget.openOn != oldWidget.openOn) {
      // It opens after the frame that asks, outside its build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_open) _show();
      });
    }
    if (widget.closeOn != oldWidget.closeOn) {
      // It closes after that frame too, as a sheet's route can't be popped
      // while the tree is built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
    }
  }

  @override
  void deactivate() {
    // The sheet stops reading it, whose context can't be looked up from here
    // on, and shows what it last built until it comes back, if it does.
    // Gone for good, it leaves the sheet standing (see dispose).
    _sheet?._popover = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _sheet?._popover = this;
  }

  @override
  void dispose() {
    widget.asks?.removeListener(_asked);
    if (_sheet case final sheet? when sheet.open) {
      sheet.outlive(from: _from, lent: _lent, leaveEscapes: _leaveEscapes);
    } else {
      _lent.leave();
      _leaveEscapeOrder();
      _sheet?.leave();
    }
    _rests.dispose();
    _sink();
    _tickerMode?.removeListener(_muteTicker);
    _growing.dispose();
    _growth.dispose();
    _takes.dispose();
    // What floats goes after this, in the same frame, and what has the focus
    // in there lets go of it through this node, which goes once it has.
    WidgetsBinding.instance.addPostFrameCallback((_) => _keys.dispose());
    super.dispose();
  }

  bool get _open =>
      (_sheet?.open ?? false) ||
      _floats && _growth.status != AnimationStatus.reverse;

  void _toggle() {
    if (_open && _rested) {
      setState(() => _rested = false);
      if (_isMenu) _joinEscapes();
      return;
    }
    if (_open) return _close();
    _show();
  }

  void _show({bool rested = false}) {
    _rested = rested;
    _lent.borrow(rested: rested);
    if (_asSheet) {
      // One going back down rises again from where it is.
      final from = _sheet?.handOver() ?? 0.0;
      final sheet = _sheet = _SheetRoute(
        this,
        from: from,
        motion: _motion,
        toTop: widget.toTop,
      );
      unawaited(Navigator.of(context).push(sheet));
    } else {
      // An opening from nothing takes its own measure; one that turns a
      // close back goes on with the close's.
      if (_growth.isDismissed) _travel.height = null;
      _take(true);
      setState(_float);
      _growth.forward();
    }
    _joinEscapes();
    _tell(true);
  }

  /// What floats takes input, or none from now on, at once ([_takes]): a
  /// press under way in it comes to nothing, and a field in it lets the
  /// keyboard go.
  void _take(bool takes) {
    _takes.open = takes;
    _keys.descendantsAreFocusable = takes;
  }

  /// [child], what floats, taking input only while it does ([_take]).
  Widget _taking(Widget child) =>
      Focus(focusNode: _keys, child: _takes.guard(child));

  void _close() {
    if (!_open) return;
    _rested = false;
    _rests.cancel();
    // From its close's first frame, what floats takes nothing.
    _take(false);
    _tell(false);
    _leaveEscapeOrder();
    _lent.giveBack();
    if (_sheet case final sheet? when sheet.open) {
      sheet.fall();
      return;
    }
    // A close from where it rests takes its measure as it stands now, as
    // what came into it since grew it; one that turns its opening back goes
    // on with the opening's.
    if (_growth.isCompleted) _travel.height = null;
    _growth.reverse();
    // A reverse that takes no time doesn't report it ended.
    if (_growth.isDismissed) _hide();
  }

  /// [sheet] has left the navigator, gone back down or taken off with what
  /// was under it.
  void _sheetGone(_SheetRoute sheet) {
    if (!identical(_sheet, sheet)) return;
    _sheet = null;
    _leaveEscapeOrder();
    if (!mounted) return;
    _tell(false);
    widget.onGone?.call();
  }

  /// [child], the control, opening the popover once the pointer rests on
  /// it, when it opens so ([Popover.hover]).
  Widget _resting(Widget child) {
    if (!widget.hover) return child;
    final rests = RestsOn<Object>(rest: _rests, on: this, child: child);
    if (!widget.hoversByKeys) return rests;
    return _KeysRest(
      onRest: (rest) => rest ? _rests.keysCome(this) : _rests.keysGo(),
      child: rests,
    );
  }

  /// [child], what floats, which stays while the pointer is in it, when the
  /// popover opens on a rest ([Popover.hover]).
  Widget _keptOpen(Widget child) =>
      widget.hover ? KeepsOpen(rest: _rests, child: child) : child;

  /// [panel] as what it floats, and as what each popover it stands in
  /// floats too ([_within]): a tap on it is in each of them, so that none
  /// closes for it, as a menu's in New team's sheet doesn't close the
  /// sheet (A90).
  Widget _owned(Widget panel) => _inWithin(
    _Within(
      popovers: [..._within, this],
      child: SelectionContainer.disabled(
        child: MenuHeld(keys: _menu, child: panel),
      ),
    ),
  );

  /// [child] inside each popover this one stands in ([_within]), so that a
  /// tap on it closes none of them.
  Widget _inWithin(Widget child) => _Within.hold(_within, child);

  /// Puts what floats away once its close has ended, and tells
  /// [Popover.onGone].
  void _hide() {
    if (!_floats) return;
    setState(_sink);
    widget.onGone?.call();
  }

  /// Joins [EscapeOrder] as it opens, as the last to: Escape closes it
  /// first, wherever the focus is, and the phone's sheet once its control has
  /// gone too, but not while a screen opened from it stands over it (A660);
  /// and [HeldHere], but for one that only tells of what the pointer is on.
  /// The keyboard goes through its items ([MenuKeys]), but for a hover's list,
  /// which isn't a menu but where a key opened it, or in the phone's sheet.
  void _joinEscapes() {
    _leaveEscapeOrder();
    final sheet = _asSheet ? _sheet : null;
    final close = sheet?._close ?? _close;
    bool open() => sheet?.open ?? _open;
    bool takes() => open() && (sheet?.isCurrent ?? true);
    final leaveOrder = EscapeOrder.join(() {
      if (!takes()) return false;
      close();
      return true;
    });
    final leaveHeld = widget.hover ? null : HeldHere.join(open);
    final leaveMenus = _isMenu
        ? _menu.open(takes: takes, close: close, dropsFromField: widget.floats)
        : null;
    _leaveEscapes = () {
      leaveOrder();
      leaveHeld?.call();
      leaveMenus?.call();
    };
  }

  /// Whether what's open is a menu to the keyboard.
  bool get _isMenu => !widget.hover || _asSheet || !_rested && MenuKeys.byKey;

  void _leaveEscapeOrder() {
    _leaveEscapes?.call();
    _leaveEscapes = null;
  }

  @override
  Widget build(BuildContext context) {
    // The sheet, a route built apart from here, comes again after this
    // frame with what it shows.
    _sheet?.refresh(_motion);
    final anchor = TapRegion(
      groupId: this,
      child: _resting(widget.anchor(context, _toggle)),
    );
    if (_overWindow) return anchor;
    // On the one placer (Floating): it follows the control in every frame,
    // keeps inside the window and above the keyboard, and grows from the
    // control's corner, its right one under a control near the window's
    // end, or over it, rises from behind it ([Popover.rises]). At the
    // pointer, it stands at it, under it or over it where it fits (L512).
    final atPointer = _AtPointer.of(context);
    return Floating(
      controller: _portal,
      // Over its control, it keeps inside the window to its very edges.
      margin: widget.over ? 0 : 8,
      rises: widget.rises,
      place: (floated) => _place(floated, atPointer: atPointer),
      growth: _growing,
      heard: !_usesEntry && _floats && _open && !_rested,
      floating: _anchoredPanel,
      child: anchor,
    );
  }

  FloatPlace _place(BuildContext context, {required bool atPointer}) {
    final foot = floatingFootOf(context);
    if (widget.over) {
      return FloatOver(
        gap: widget.gap,
        left: widget.overLeft,
        outdent: widget.outdent,
        top: MediaQuery.paddingOf(context).top,
      );
    }
    return atPointer
        ? FloatBelow.atPointer(foot: foot)
        : FloatBelow(
            gap: widget.gap,
            outdent: widget.outdent,
            toEnd: widget.toEnd,
            orAbove: widget.orAbove,
            needs: widget.needs,
            foot: foot,
          );
  }

  // Menus opened inside this panel stand at their controls. A menu takes
  // clicks only while its control's view does.
  Widget _anchoredPanel(BuildContext context) => KeyedSubtree(
    key: _panelKey,
    child: _AtPointer(
      at: false,
      child: TapRegion(
        groupId: this,
        onTapOutside: (_) => _close(),
        child: PointerGate.around(
          this.context,
          _keptOpen(
            _taking(_owned(_outOfSheet(widget.panel(context, _close)))),
          ),
        ),
      ),
    ),
  );

  /// [panel], floating from a control in the phone's sheet ([Popover.floats]),
  /// as a menu rather than as the sheet's, whose sizes it doesn't take.
  Widget _outOfSheet(Widget panel) =>
      widget.floats ? _Sheet(route: null, child: panel) : panel;

  /// The sheet [width] wide across the window's middle,
  /// [Popover.sheetTop] under its top, over the scrim, which takes what is
  /// clicked outside it: coming down at its full size from above the
  /// window's top as the scrim fades in, and going back up as it fades out
  /// ([Popover.sheetWidth]). Laid out with the overlay, rather than from
  /// where the control is at each frame, so that nothing runs while it
  /// stands open.
  ///
  /// The scrim is the sheet's, so a click on it closes the sheet alone: for
  /// each popover the sheet stands in, as Reset now's confirm in Providers
  /// (A125), it is inside, as the sheet is ([_owned]).
  Widget _sheetOver(BuildContext context, {required double width}) {
    return Stack(
      children: [
        Positioned.fill(
          child: _inWithin(
            FadeTransition(
              opacity: _growing,
              child: PointerGate.around(
                this.context,
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  child: ColoredBox(color: Palette.of(context).scrim),
                ),
              ),
            ),
          ),
        ),
        // Laid out where it is on its way, so that what's clicked on it as
        // it comes is its, not the scrim's.
        Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _DownFromTop(
              width: width,
              down: _growing,
              travel: _travel,
            ),
            child: TapRegion(
              groupId: this,
              onTapOutside: (_) => _close(),
              child: PointerGate.around(
                this.context,
                ScrolledInSheet(
                  child: _taking(_owned(widget.panel(context, _close))),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tells [onRest] as the keyboard comes on [child], a control, and as it goes on
/// ([Popover.hoversByKeys]).
class _KeysRest extends StatefulWidget {
  const _KeysRest({required this.onRest, required this.child});

  final ValueChanged<bool> onRest;
  final Widget child;

  @override
  State<_KeysRest> createState() => _KeysRestState();
}

class _KeysRestState extends State<_KeysRest> implements KeysWithin {
  @override
  bool get keyIsRow => false;

  @override
  void keysWithin({required bool within}) {
    if (mounted) widget.onRest(within);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Lays the sheet over the window ([Popover.sheetWidth]) [width] wide
/// across the window's middle, no taller than the window leaves it under
/// [Popover.sheetTop] and over [Popover.sheetFoot], and as far down from
/// above the window's top as it has come ([down]): its foot on the window's
/// top at 0, [Popover.sheetTop] under it at 1, by the height it had as it
/// set off ([travel]).
class _DownFromTop extends SingleChildLayoutDelegate {
  _DownFromTop({required this.width, required this.down, required this.travel})
    : super(relayout: down);

  final double width;
  final Animation<double> down;
  final _Travel travel;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.min(width, constraints.maxWidth),
      ).copyWith(
        maxHeight: math.max(
          0,
          constraints.maxHeight - Popover.sheetTop - Popover.sheetFoot,
        ),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final height = travel.height ??= childSize.height;
    return Offset(
      math.max(0, (size.width - width) / 2),
      Popover.sheetTop - (1 - down.value) * (Popover.sheetTop + height),
    );
  }

  @override
  bool shouldRelayout(_DownFromTop oldDelegate) =>
      oldDelegate.width != width ||
      oldDelegate.down != down ||
      oldDelegate.travel != travel;
}

/// The height a sheet over the window travels by on its way down or back
/// up (A241, rounds 3 and 4): its own as its motion sets off from rest, an
/// opening from nothing or a close from where it rests, kept as it moves,
/// so that what comes into it on its way, as Post review's drafts do, grows
/// it down while its top goes on its way, never back. One turned back on
/// its way keeps it. Its popover clears it as each motion sets off from
/// rest and once its close has ended, never by a layout, which a sheet
/// already gone doesn't have; its first layout after takes its measure.
class _Travel {
  double? height;
}

/// The popovers [child] floats in, outermost first, which a popover in
/// it floats its own panel in too ([_PopoverState._owned]).
class _Within extends InheritedWidget {
  const _Within({required this.popovers, required super.child});

  final List<Object> popovers;

  static List<Object> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Within>()?.popovers ??
      const [];

  /// [child] inside each of [popovers], so that a tap on it closes none.
  static Widget hold(List<Object> popovers, Widget child) {
    var inside = child;
    for (final popover in popovers) {
      inside = TapRegion(groupId: popover, child: inside);
    }
    return inside;
  }

  @override
  bool updateShouldNotify(_Within oldWidget) =>
      !listEquals(popovers, oldWidget.popovers);
}

/// [child], whose popovers' panels and sheets stand in [group]'s taps too,
/// as a popover's do in each popover it stands in (A90): a tap on what they
/// float is in [group], so that what closes on a tap outside it, as an
/// issue's Glance does with its tap group, stays for it.
class PopoversWithin extends StatelessWidget {
  const PopoversWithin({super.key, required this.group, required this.child});

  final Object group;
  final Widget child;

  /// What [context] stands in whose taps are its own, outermost first, for
  /// what shows elsewhere of what was done there to [hold] itself in.
  static List<Object> of(BuildContext context) => _Within.of(context);

  /// [child], elsewhere in the window, in the taps of each of [groups]: a tap
  /// on it closes none of them.
  static Widget hold(List<Object> groups, Widget child) =>
      _Within.hold(groups, child);

  @override
  Widget build(BuildContext context) =>
      _Within(popovers: [..._Within.of(context), group], child: child);
}

/// How a sheet on the phone follows a swipe, the popover's and a page's
/// alike (L97): where it is on its rise, from the screen's foot at 0 to its
/// place at 1, goes down with the finger, and let go, it closes when flung
/// down or swiped past its half, and settles back otherwise.
abstract final class SheetSwipe {
  /// How fast a swipe down closes a sheet however far it went, in logical
  /// px a second: Material's bottom sheet's.
  static const fling = 700.0;

  /// Where a swipe [delta] down takes a sheet [height] tall from [at] on
  /// its rise, past its place too; null once it gets to the foot, where it
  /// closes.
  static double? follow(double at, double height, double delta) {
    final to = at - delta / height;
    return to <= 0 ? null : to;
  }

  /// Whether a sheet let go at [velocity], in logical px a second down,
  /// from [at] on its rise, closes.
  static bool closes(double at, double velocity) => velocity > fling || at < .5;

  /// Takes a sheet, [panel] on its [rise], down with a finger that swipes
  /// back [across] of the screen's width (A587): as many points as the
  /// finger went, never all the way, which Back takes it.
  static void sinks(
    AnimationController rise,
    BuildContext? panel,
    double across,
  ) {
    final height = panel?.size?.height ?? 0;
    if (panel == null || height == 0) return;
    final by = across * MediaQuery.sizeOf(panel).width;
    rise.value = math.max(.05, 1 - by / height);
  }

  /// The scrim a page's sheet pulled up leaves between it and the app bar
  /// above it (design page 21, Pulled up).
  static const underAppBar = 8.0;

  /// Whether a sheet let go at [velocity] down, [pulled] of the way from
  /// where it rests to where it's pulled up, rises there: flung up, or
  /// let go past half way and not flung down; else it rests again.
  static bool rises(double pulled, double velocity) =>
      velocity < -fling || (velocity <= fling && pulled >= .5);
}

/// Where a phone's sheet rests and where it's pulled up to (phone.md, *A
/// sheet pulls up*; A96), the popover's and a page's alike: one whose
/// content is longer than it rests where it opens, [rest] tall, and pulled
/// up, by its grab or by what scrolls in it, before that scrolls, it
/// takes the room above, [full] tall: a page's sheet the room under its
/// app bar, the popover's up to its gap. Pulled down it rests
/// again, and further down it goes, as [SheetSwipe] has it. It follows the
/// finger, and let go between its rests it settles on the nearer, or the
/// one it's flung to, on the one curve; with no time, at once.
class SheetRests {
  SheetRests({required TickerProvider vsync})
    : _pulled = AnimationController(vsync: vsync);

  final AnimationController _pulled;

  /// How far it's pulled up, from where it rests, at 0, to [full], at 1.
  Animation<double> get pulled => _pulled;

  /// How tall it rests, and how tall it is pulled up, as last laid out.
  var rest = 0.0;
  var full = 0.0;

  /// How tall it is now, on its way between its rests.
  double get height => rest + math.max(0.0, full - rest) * _pulled.value;

  /// Whether it is on its way between its rests, pulled part of the way or
  /// settling.
  bool get between => _pulled.value > 0 && _pulled.value < 1;

  /// Whether a pull up takes it, [height] tall at its place, up: with room
  /// above it, and what it holds longer than it at rest, which takes all
  /// the room it rests in, or pulled part of the way.
  bool rises(double height) =>
      full - rest > precisionErrorTolerance &&
      _pulled.value < 1 &&
      (_pulled.value > 0 || height >= rest - precisionErrorTolerance);

  /// Takes [delta] of a pull on a sheet [height] tall, [rise] of the way up
  /// from the screen's foot to its place, as a swipe of it does: down, its
  /// pull gives way first, then it goes down, and [close] once at the foot;
  /// up, it comes back to its place first, then rises while it can. Returns
  /// what of [delta] it doesn't take: what goes up past where it can go.
  double follow(
    AnimationController rise,
    double height,
    double delta,
    VoidCallback close,
  ) {
    if (delta > 0) {
      final wasPulled = _pulled.value > 0;
      final left = _pull(delta);
      if (left <= 0) return 0;
      // Pulled until now, it's as tall as where it rests from here on,
      // whatever it was laid out at last, so it follows the finger one to
      // one past there too.
      final to = SheetSwipe.follow(rise.value, wasPulled ? rest : height, left);
      if (to == null) {
        close();
      } else {
        rise.value = to;
      }
      return 0;
    }
    var left = delta;
    if (rise.value < 1) {
      final to = SheetSwipe.follow(rise.value, height, left)!;
      // Which stops at its place.
      rise.value = to;
      if (to <= 1) return 0;
      left = (1 - to) * height;
    }
    return rises(height) ? _pull(left) : left;
  }

  /// Takes [delta] of a pull into how far it is pulled up, and returns
  /// what of it goes past its rests.
  double _pull(double delta) {
    final at = _pulled.value;
    final span = full - rest;
    if (delta > 0 && at == 0) return delta;
    // A pull takes it from a settle.
    _pulled.stop();
    if (span <= precisionErrorTolerance) {
      _pulled.value = 0;
      return delta;
    }
    final to = at - delta / span;
    final now = clampDouble(to, 0, 1);
    _pulled.value = now;
    return (now - to) * span;
  }

  /// Let go at [velocity] down, a sheet [height] tall, [rise] of the way up
  /// to its place: pulled up, part of the way or all of it, or flung up at
  /// its place, it settles on the rest it goes to, [duration] long; else it
  /// settles back to its place or [close]s, as a swipe of it does.
  void let(
    AnimationController rise,
    double height,
    double velocity,
    Duration duration,
    VoidCallback close,
  ) {
    final at = _pulled.value;
    if (rise.value >= 1 &&
        (at > 0 || (velocity < -SheetSwipe.fling && rises(height)))) {
      unawaited(
        _pulled.animateTo(
          SheetSwipe.rises(at, velocity) ? 1 : 0,
          duration: duration,
          curve: Motion.curve,
        ),
      );
      return;
    }
    if (SheetSwipe.closes(rise.value, velocity)) return close();
    unawaited(rise.animateTo(1, duration: duration, curve: Motion.curve));
  }

  /// Back where it rests, at once, as the sheet goes.
  void reset() => _pulled.value = 0;

  void dispose() => _pulled.dispose();
}

/// A phone's sheet as what scrolls in it moves it ([SheetScroll]): the
/// popover's or a page's.
abstract interface class SheetMoves {
  /// Takes [delta] of a pull, down when more than zero, as a swipe of the
  /// sheet does, and returns what of it the sheet doesn't take.
  double follow(double delta);

  /// Let go at [velocity], in logical px a second down.
  void let(double velocity);

  /// Whether a pull is the sheet's from its first move: while it is below
  /// its place, or between its rests.
  bool get moving;

  /// Whether a pull up on what scrolls in it takes the sheet up first,
  /// however far that is scrolled ([SheetRests]).
  bool get rises;

  /// How far it's pulled up, from where it rests, at 0, to as tall as it
  /// goes, at 1 ([SheetRests.pulled]).
  double get pulled;
}

/// The phone's sheet that a thread or a question whole in it hands a pull
/// to as its list does ([SheetScroll]; A96): a page's, while it holds
/// them.
class SheetPulls extends InheritedWidget {
  const SheetPulls({super.key, required this.sheet, required super.child});

  final SheetMoves sheet;

  /// The sheet [context] is in, if any.
  static SheetMoves? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetPulls>()?.sheet;

  @override
  bool updateShouldNotify(SheetPulls oldWidget) => sheet != oldWidget.sheet;
}

/// [child], whose [onBack] Android's Back calls in the phone's sheet it
/// stands in, while it [takes] it, in place of closing the sheet: a step
/// back to what the sheet showed before, as a view's ‹ (A225). The latest
/// to take it has it; the sheet closes on Back once none does. Outside a
/// phone's sheet it does nothing.
class SheetBack extends StatefulWidget {
  const SheetBack({
    super.key,
    required this.onBack,
    this.takes = true,
    required this.child,
  });

  final VoidCallback onBack;

  /// Whether it takes Back now.
  final bool takes;
  final Widget child;

  @override
  State<SheetBack> createState() => _SheetBackState();
}

class _SheetBackState extends State<SheetBack> {
  /// The sheet it stands in, if any.
  _SheetRoute? _sheet;

  /// The sheet it takes Back in, while it does.
  _SheetRoute? _holds;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sheet = _Sheet.of(context)?.route;
    _hold();
  }

  @override
  void didUpdateWidget(SheetBack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _hold();
  }

  @override
  void dispose() {
    _holds?._backs.remove(this);
    super.dispose();
  }

  void _hold() {
    final sheet = widget.takes ? _sheet : null;
    if (identical(sheet, _holds)) return;
    _holds?._backs.remove(this);
    _holds = sheet?.._backs.add(this);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The phone's sheet: a route of its own over the scrim, whose barrier keeps
/// what is under it from screen readers, and which leaves the focus where it
/// was. It rises from the screen's foot and goes back down on the one curve
/// (motion.md's phone row), and follows a swipe, or a pull past the top of
/// a menu that scrolls. One whose content is longer than it, resting lower
/// than its gap, as under a control low on the screen, is pulled up to its
/// gap, and rests again ([SheetRests]); one already there stays, and what
/// it holds scrolls.
class _SheetRoute extends PopupRoute<void>
    implements SheetMoves, SwipedBack, CoversScreen {
  _SheetRoute(
    this._popover, {
    required this._from,
    required this._motion,
    required this._toTop,
  }) : _menu = _popover!._menu,
       super(requestFocus: false);

  /// The keyboard in the menu it holds, which outlives its control as it does.
  final MenuKeys _menu;

  /// Where it rests and where it's pulled up to.
  late final SheetRests _rests;

  @override
  void install() {
    super.install();
    _rests = SheetRests(vsync: navigator!)..pulled.addListener(_moved);
  }

  /// What opened it, while it is in the tree, until it leaves.
  _PopoverState? _popover;

  /// Where it rises from: the foot, or where one going back down was.
  final double _from;

  Motion _motion;

  /// The sheet, whose height a swipe moves it by.
  final _sheet = GlobalKey();

  /// Its menu's scroll, which hands it a pull past the menu's top.
  late final _scroll = SheetScroll(this);

  /// Counts the times what it shows comes again (see [refresh]).
  final _shown = ValueNotifier(0);
  var _refreshing = false;

  /// The themes between the navigator and what opened it, and the panel,
  /// as last built while what opened it was there.
  CapturedThemes? _themes;
  Widget? _panel;

  /// The gate of the view that opened it, as last found while what opened it
  /// was there.
  PointerGate? _gate;

  /// Its own gate, open until it goes back down: from its close's first
  /// frame it takes nothing, as a popover's panel doesn't
  /// ([_PopoverState._takes]; A241, round 5).
  final _takes = PointerGate();

  /// The sheet's keyboard, which goes by [_gate] as its taps do: the route
  /// has its own focus, apart from the view's, so nothing in the sheet has
  /// the keyboard or takes it while that view takes none.
  final _keyboard = FocusNode(
    debugLabel: 'Sheet',
    canRequestFocus: false,
    skipTraversal: true,
  );

  var _gone = false;

  /// Whether it has grown to the screen's top ([Popover.growSheet]).
  final _whole = ValueNotifier(false);

  /// Whether what it holds takes it up to the screen's top ([Popover.toTop]).
  final bool _toTop;

  void _grow() => _whole.value = true;

  /// What takes Android's Back in it, a step back inside it, before it
  /// closes ([SheetBack]): the latest has it.
  final _backs = <_SheetBackState>[];

  /// Whether another sheet stands over it, as a member's card over New
  /// team's, whose the keyboard is while it does, unless the keyboard's
  /// box is still this one's, as New project's folder under its
  /// completions.
  final _covered = ValueNotifier(false);

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    super.didChangeNext(nextRoute);
    _covered.value = nextRoute is _SheetRoute;
  }

  /// The scrim a sheet that needs more room than it has leaves above it,
  /// under the system's bar: Material's gap, which keeps the control that
  /// opened it in sight, where a tap closes it.
  static const _gap = 72.0;

  /// The scrim it leaves under a control it stops under ([_gapUnder]).
  static const _underControl = 8.0;

  /// The gap such a sheet leaves under the system's bar, given its [screen],
  /// [height] tall, and how tall the bar is, [bar]: [_gap], or, under a
  /// control in the screen's upper half that stands lower than that, as
  /// New chat's chips in their row of their own (L128), [_underControl]
  /// under the control's foot, so that it stays in sight. Over a
  /// [keyboard], which leaves it little room, it keeps Material's, and with
  /// no control drawn, as a sheet a row's menu opens (A472), since nothing
  /// is there to keep in sight.
  double _gapUnder(
    RenderObject? screen,
    double height,
    double bar, {
    required double keyboard,
  }) {
    final popover = _popover;
    // With its control gone, it stands where it stood.
    if (popover == null && keyboard == 0) return _lastGap;
    final gap = _gapOf(
      popover?.context.findRenderObject(),
      screen,
      height,
      bar,
      keyboard: keyboard,
    );
    if (keyboard == 0) _lastGap = gap;
    return gap;
  }

  /// The gap it last left over no keyboard ([_gapUnder]).
  var _lastGap = _gap;

  static double _gapOf(
    RenderObject? control,
    RenderObject? screen,
    double height,
    double bar, {
    required double keyboard,
  }) {
    if (keyboard > 0 ||
        screen is! RenderBox ||
        !screen.attached ||
        control is! RenderBox ||
        !control.attached ||
        !control.hasSize ||
        control.size.isEmpty) {
      return _gap;
    }
    final foot = screen
        .globalToLocal(control.localToGlobal(Offset(0, control.size.height)))
        .dy;
    // Under a control in the screen's lower half, as a foot's button, it
    // keeps Material's.
    if (foot > height / 2) return _gap;
    return math.max(_gap, foot + _underControl - bar);
  }

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => _motion.medium;

  @override
  Duration get reverseTransitionDuration => _motion.medium;

  /// Whether it is open: rising or risen, not going back down.
  bool get open => isActive && (controller?.isForwardOrCompleted ?? false);

  /// Whether it is below its place: rising, pulled down, settling back, or
  /// going back down; or between its rests. A pull on it then is its own.
  @override
  bool get moving => !open || controller!.value < 1 || _rests.between;

  @override
  bool get rises =>
      open && controller!.value >= 1 && _rests.rises(_height ?? 0);

  @override
  double get pulled => _rests.pulled.value;

  /// How tall the sheet is, once laid out.
  double? get _height => _sheet.currentContext?.size?.height;

  @override
  final cover = SheetCover();

  /// Whether it says what it covers after this frame.
  var _tellsCover = false;

  /// It moves, if only to another of its rests or with the keyboard: it covers
  /// nothing in the frame that draws it there.
  void _moved() {
    cover.tell(null);
    if (!moving) _tellCover();
  }

  /// Says what it covers at rest after this frame and each that comes, asking
  /// for none, until it moves.
  void _tellCover() {
    if (_tellsCover) return;
    _tellsCover = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _tellsCover = false;
      if (_gone || moving) return;
      Rect? standsAt(BuildContext? context) =>
          switch (context?.findRenderObject()) {
            final RenderBox box when box.hasSize => MatrixUtils.transformRect(
              box.getTransformTo(null),
              Offset.zero & box.size,
            ),
            _ => null,
          };
      final sheet = standsAt(_sheet.currentContext);
      final screen = standsAt(navigator?.context);
      if (sheet != null && screen != null) {
        cover.tell((sheet: sheet, screen: screen));
      }
      _tellCover();
    });
  }

  @override
  AnimationController createAnimationController() =>
      super.createAnimationController()
        ..value = _from
        ..addListener(_moved)
        ..addStatusListener((_) => _moved());

  @override
  TickerFuture didPush() {
    super.didPush();
    // From where it starts, on the one curve, as long as its fall.
    final risen = controller!.animateTo(
      1,
      duration: _motion.medium,
      curve: Motion.curve,
    );
    // One that takes another's place where it stood is up at once.
    _moved();
    return risen;
  }

  @override
  bool didPop(void result) {
    _stopTaking();
    _leavesOrder();
    final popped = super.didPop(result);
    // From where a swipe left it, on the one curve, as long as its rise.
    // Popped, it lets Back and a tap reach what is under it as it goes.
    if (!controller!.isDismissed) {
      controller!.animateBack(0, duration: _motion.medium, curve: Motion.curve);
    }
    return popped;
  }

  @override
  void dispose() {
    _gone = true;
    _leavesOrder();
    _lent?.leave();
    _popover?._sheetGone(this);
    _gate?.removeListener(_gateMoved);
    _keyboard.dispose();
    _takes.dispose();
    _scroll.dispose();
    _shown.dispose();
    _whole.dispose();
    _covered.dispose();
    _rests.dispose();
    cover.dispose();
    super.dispose();
  }

  /// Goes back down: popped when it's on top, or gone at once from under
  /// another.
  void fall() {
    if (!open) return;
    _stopTaking();
    if (isCurrent) {
      navigator!.pop();
    } else {
      navigator!.removeRoute(this);
    }
  }

  /// Where it is as it goes back down, for one rising again in its place,
  /// which it leaves to at once.
  double handOver() {
    final at = controller!.value;
    if (!isActive && !controller!.isDismissed) {
      controller!.stop();
      navigator!.finalizeRoute(this);
    }
    return at;
  }

  /// The keys it gives back as it closes, and what takes it out of
  /// [EscapeOrder], [HeldHere] and the menus open, both its own once its
  /// control has gone ([outlive]).
  LentKeys? _lent;
  VoidCallback? _leaveEscapes;

  /// Its control has gone while it's open: it stands as it last showed, and
  /// closes as it would have, by itself. It goes with where its control
  /// stood, [from]; the navigator takes it with the screen.
  void outlive({
    required OpenedFrom from,
    required LentKeys lent,
    required VoidCallback? leaveEscapes,
  }) {
    _popover = null;
    _lent = lent;
    _leaveEscapes = leaveEscapes;
    from.takesAlong(this);
  }

  void _leavesOrder() {
    _leaveEscapes?.call();
    _leaveEscapes = null;
  }

  /// It leaves at once if open, after this frame, as a route can't leave the
  /// navigator while the tree is being built.
  void leave() {
    _popover = null;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone && isActive) navigator!.removeRoute(this);
    });
  }

  /// What it shows comes again with what opened it, after this frame: a
  /// route can't be built again from another's build, nor from its layout,
  /// where the new chat's header builds its chips.
  void refresh(Motion motion) {
    _motion = motion;
    if (_refreshing) return;
    _refreshing = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _refreshing = false;
      if (!_gone) _shown.value++;
    });
  }

  void _close() {
    if (_popover case final popover?) return popover._close();
    if (!open) return;
    _lent?.giveBack();
    _lent = null;
    fall();
  }

  /// Android's Back: a step back inside it where something in it takes
  /// that ([SheetBack]), else it closes.
  void _back() {
    if (_backs.lastOrNull case final step?) {
      step.widget.onBack();
    } else {
      _close();
    }
  }

  /// Takes the sheet down by [delta], as a swipe of it does, or back up by
  /// a negative one, and closes it once it gets to the foot; pulled up, it
  /// rests again first, and a pull up past its place pulls it up while its
  /// content is longer than it ([SheetRests]). Returns what of [delta] it
  /// doesn't take: what goes up past where it can go.
  @override
  double follow(double delta) {
    if (!open) return 0;
    final height = _height;
    if (height == null || height == 0) return delta;
    return _rests.follow(controller!, height, delta, _close);
  }

  /// Let go at [velocity], in logical px a second down, the sheet closes
  /// when flung down or swiped past its half, and settles back otherwise;
  /// between its rests, it settles on one ([SheetRests]).
  @override
  void let(double velocity) {
    if (!open) return;
    _rests.let(controller!, _height ?? 0, velocity, _motion.medium, _close);
  }

  /// Android's swipe back takes it down while Back closes it: at its place,
  /// on top, with no step back in it ([SheetBack]).
  @override
  bool get takesSwipe =>
      open &&
      isCurrent &&
      controller!.isCompleted &&
      _backs.isEmpty &&
      _motion.medium > Duration.zero;

  @override
  void swipeTakes({required bool left}) {}

  @override
  void swipeFollows({required double across, required double down}) {
    if (!open) return;
    SheetSwipe.sinks(controller!, _sheet.currentContext, across);
  }

  @override
  bool get swipeHolds => open;

  @override
  void swipeStays() {
    if (!open) return;
    unawaited(
      controller!.animateTo(1, duration: _motion.medium, curve: Motion.curve),
    );
  }

  /// [child] in the themes between the navigator and what opened it, such
  /// as the type a frame's ground sets.
  Widget _themed(Widget child) {
    if (_popover case final popover? when popover.mounted) {
      _themes = InheritedTheme.capture(
        from: popover.context,
        to: navigator!.context,
      );
    }
    return _themes?.wrap(child) ?? child;
  }

  /// [child] under the gate of the view that opened it: the sheet and its
  /// scrim take taps only while that view does, so a leaving chat's take
  /// none ([PointerGate.around]), and the sheet's keyboard follows it. A
  /// popover in the sheet, in a route of its own outside the view, goes by
  /// the same gate, as one in a panel in the overlay does.
  Widget _gated(Widget child) {
    if (_popover case final popover? when popover.mounted) {
      final gate = popover.context
          .getInheritedWidgetOfExactType<PointerGateScope>()
          ?.gate;
      if (!identical(gate, _gate)) {
        _gate?.removeListener(_gateMoved);
        _gate = gate?..addListener(_gateMoved);
        _gateMoved();
      }
    }
    final own = _takes.guard(child);
    return switch (_gate) {
      final gate? => PointerGateScope(gate: gate, child: gate.guard(own)),
      null => own,
    };
  }

  /// It goes back down: it takes nothing from now on, at once.
  void _stopTaking() {
    _takes.open = false;
    _gateMoved();
  }

  /// The gate opened or closed, and the sheet's keyboard with it, at once.
  void _gateMoved() =>
      _keyboard.descendantsAreFocusable = (_gate?.open ?? true) && _takes.open;

  Widget _buildPanel(BuildContext context) {
    if (_popover case final popover? when popover.mounted) {
      _panel = popover.widget.panel(context, _close);
    }
    return _panel ?? const SizedBox.shrink();
  }

  @override
  Widget buildModalBarrier() => _themed(
    Builder(
      builder: (context) {
        final scrim = Palette.of(context).scrim;
        final animation = this.animation!;
        final color = animation.drive(
          ColorTween(begin: scrim.withValues(alpha: 0), end: scrim),
        );
        // Going back down, it lets a tap through to what is under it, and
        // its gate, inside, hears none.
        return ListenableBuilder(
          listenable: animation,
          builder: (context, barrier) => StatusBarGround(
            color: color.value!,
            child: IgnorePointer(
              ignoring: !animation.isForwardOrCompleted,
              child: barrier,
            ),
          ),
          child: _gated(AnimatedModalBarrier(color: color, onDismiss: _close)),
        );
      },
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Focus.withExternalFocusNode(
    focusNode: _keyboard,
    includeSemantics: false,
    child: _SheetPage(route: this),
  );
}

/// The sheet, at the screen's foot.
class _SheetPage extends StatefulWidget {
  const _SheetPage({required this.route});

  final _SheetRoute route;

  @override
  State<_SheetPage> createState() => _SheetPageState();
}

class _SheetPageState extends State<_SheetPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// Where the sheet is: below the screen's foot, risen, or on its way
  /// between.
  late final _rising = widget.route.animation!.drive(
    Tween(begin: const Offset(0, 1), end: Offset.zero),
  );

  /// How far it has grown from its height to the screen's top, once it
  /// grows ([Popover.growSheet]), on the one curve, as long as its rise.
  late final AnimationController _growth;
  late final CurvedAnimation _growing;

  /// Its height as it started to grow.
  var _grewFrom = 0.0;

  @override
  void initState() {
    super.initState();
    _growth = AnimationController(vsync: this);
    _growing = Motion.curved(_growth);
    widget.route._shown.addListener(_again);
    widget.route._whole.addListener(_grow);
    widget.route._covered.addListener(_again);
    widget.route._keyboard.addListener(_focusMoved);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    widget.route._shown.removeListener(_again);
    widget.route._whole.removeListener(_grow);
    widget.route._covered.removeListener(_again);
    widget.route._keyboard.removeListener(_focusMoved);
    WidgetsBinding.instance.removeObserver(this);
    _growing.dispose();
    _growth.dispose();
    super.dispose();
  }

  void _again() => setState(() {});

  /// Whether the keyboard is its own matters only under another sheet.
  void _focusMoved() {
    if (!widget.route._covered.value) return;
    widget.route._moved();
    setState(() {});
  }

  /// The keyboard came or went, or the phone turned: the sheet moves with it,
  /// in the frame that comes (A647).
  @override
  void didChangeMetrics() => widget.route._moved();

  void _grow() {
    _grewFrom = widget.route._sheet.currentContext?.size?.height ?? 0;
    _growth.duration = widget.route._motion.medium;
    unawaited(_growth.forward());
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    // The keyboard is the sheet's that holds its box: one under another, as
    // New team's under a member's card while its name edits, stands where
    // it stood rather than squeezing above the keyboard for what it
    // doesn't hold.
    final keyboard = route._covered.value && !route._keyboard.hasFocus
        ? 0.0
        : MediaQuery.viewInsetsOf(context).bottom;
    return route._themed(
      PopScope(
        // Back steps back inside it, or closes it, before it goes back.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) route._back();
        },
        child: Semantics(
          container: true,
          // The sheet takes taps only while the view of its control does, as
          // its scrim does. Going down, its route takes none, and its gate
          // hears none.
          child: route._gated(
            // The screen it spans, under a window's title bar when one
            // stands above the screen.
            LayoutBuilder(
              builder: (context, screen) {
                // The room above the keyboard and under the system's bar, less
                // the gap, which a panel taller than it scrolls in, as
                // MenuPanel does; the whole of it, gap and all, once grown.
                final whole = route._whole.value;
                final bar = MediaQuery.paddingOf(context).top;
                final under = math.max(0.0, screen.maxHeight - keyboard - bar);
                // One that stands up to the screen's top has no gap
                // ([Popover.toTop]), nor has one over a keyboard in a window
                // as short as a phone's turned sideways, as a page's sheet
                // there: a box in it and its buttons need all of it (L647).
                final room = math.max(
                  0.0,
                  under -
                      (whole ||
                              route._toTop ||
                              keyboard > 0 && inShortWindow(context)
                          ? 0
                          : route._gapUnder(
                              context.findRenderObject(),
                              screen.maxHeight,
                              bar,
                              keyboard: keyboard,
                            )),
                );
                // Resting lower, as under New chat's chips (L128), it is
                // pulled up to Material's gap, where the app bar stays in
                // sight; one already there rests there (A96).
                route._rests
                  ..rest = room
                  ..full = math.max(room, under - _SheetRoute._gap);
                final panel = KeyedSubtree(
                  key: route._sheet,
                  // It holds its rows' menus, as a screen does.
                  child: OnTop(
                    child: RowMenus(
                      child: MenuHeld(
                        keys: route._menu,
                        child: ScrolledInSheet(
                          child: route._buildPanel(context),
                        ),
                      ),
                    ),
                  ),
                );
                final beside = Sizes.of(context).besideSheet(
                  screen.maxWidth,
                  ratio: MediaQuery.devicePixelRatioOf(context),
                );
                return Stack(
                  children: [
                    Positioned(
                      left: beside,
                      right: beside,
                      bottom: keyboard,
                      child: ListenableBuilder(
                        listenable: route._rests.pulled,
                        // On its way up, and up, as tall as it's been pulled.
                        builder: (context, sheet) => ConstrainedBox(
                          constraints: route._rests.pulled.value > 0
                              ? BoxConstraints.tightFor(
                                  height: route._rests.height,
                                )
                              : BoxConstraints(maxHeight: room),
                          child: sheet,
                        ),
                        child: SlideTransition(
                          position: _rising,
                          child: GestureDetector(
                            onVerticalDragUpdate: (details) =>
                                route.follow(details.primaryDelta!),
                            onVerticalDragEnd: (details) =>
                                route.let(details.velocity.pixelsPerSecond.dy),
                            child: _Sheet(
                              route: route,
                              child: !whole
                                  ? panel
                                  // Grown, it is at least as tall as it has
                                  // grown to, from its height then to the
                                  // whole room.
                                  : AnimatedBuilder(
                                      animation: _growing,
                                      builder: (context, panel) =>
                                          ConstrainedBox(
                                            constraints: BoxConstraints(
                                              minHeight: math.min(
                                                room,
                                                _grewFrom +
                                                    (room - _grewFrom) *
                                                        _growing.value,
                                              ),
                                            ),
                                            child: panel,
                                          ),
                                      child: panel,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] at the phone's sheets' sizes ([SheetSizes]) outside a sheet, as
/// a new chat's card standing in the phone's chat area as its sheet drew it
/// (picker.md, *A new chat*; A262): [Popover.sheetSized] holds in it, and
/// [Popover.inSheet] doesn't, as it has no sheet's grab, scroll or ground.
class SheetSized extends InheritedWidget {
  const SheetSized({super.key, required super.child});

  /// Whether [context] is under one.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetSized>() != null;

  @override
  bool updateShouldNotify(SheetSized oldWidget) => false;
}

/// Where a phone's sheet or question was opened from, which it goes with once
/// what opened it has gone ([Popover], [AskOnce]; A570): the sheet that stood
/// in, if any, and the view, a chat's or another. So a control that goes by
/// itself, as Home's foot does out of reach, leaves it standing, and one that
/// goes with its chat, as another opens, takes it along.
class OpenedFrom {
  const OpenedFrom._(this._sheet, this._view, this._gate);

  factory OpenedFrom.of(BuildContext context) {
    final view = context
        .getElementForInheritedWidgetOfExactType<PointerGateScope>();
    return OpenedFrom._(
      _Sheet.of(context)?.route,
      view,
      (view?.widget as PointerGateScope?)?.gate,
    );
  }

  final ModalRoute<void>? _sheet;

  /// The view, and its gate, open while it's the one that shows
  /// ([PointerGate]); null in none.
  final BuildContext? _view;
  final PointerGate? _gate;

  /// What opened [route] has gone: [route] goes too, now or once this does,
  /// after the frame, as a route can't leave the navigator while the tree is
  /// built.
  void takesAlong(ModalRoute<void> route) {
    void look([VoidCallback? stands]) => SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (!route.isActive) return;
        if (!_stands(route)) return route.navigator!.removeRoute(route);
        stands?.call();
      })
      ..ensureVisualUpdate();
    look(() {
      _gate?.addListener(look);
      unawaited(route.popped.then((_) => _gate?.removeListener(look)));
      unawaited(_sheet?.popped.then((_) => look()));
    });
  }

  /// Whether it still stands under [route]: the sheet open, the view there,
  /// and the one that shows, unless another screen is over both, as over a
  /// chat on the phone, which Back brings back with what's open in it.
  bool _stands(ModalRoute<void> route) =>
      (_sheet?.isActive ?? true) &&
      (_view?.mounted ?? true) &&
      ((_gate?.open ?? true) || !route.isCurrent);
}

/// Marks a popover's panel as the phone's sheet, with the scroll that hands
/// the sheet a pull past its menu's top.
class _Sheet extends InheritedWidget {
  const _Sheet({required this.route, required super.child});

  /// The sheet's route; none under a menu that floats from inside it
  /// ([Popover.floats]), which isn't in the sheet.
  final _SheetRoute? route;

  ScrollController get scroll => route!._scroll;

  static _Sheet? of(BuildContext context) =>
      switch (context.dependOnInheritedWidgetOfExactType<_Sheet>()) {
        final sheet? when sheet.route != null => sheet,
        _ => null,
      };

  @override
  bool updateShouldNotify(_Sheet oldWidget) => route != oldWidget.route;
}

/// The scroll of what scrolls in a phone's sheet, as a menu's items, which
/// hands [sheet] a pull down past its top, and a pull up while the sheet
/// rises (A96): the popover's sheet's, and a page's list's, thread's and
/// question's. The sheet never slides over what it holds: that comes to its
/// top before the sheet goes down, and goes down with it, its top line
/// where it was (the owner, 2026-12-22: "scrolling a bottom sheet down
/// should always pull the top of the content down instead of pulling the
/// sheet down over the top of the content"; A419).
///
/// It takes a drag whether or not what it holds is longer than it (L183):
/// a pull up by its list grows the list as the sheet rises, and once all
/// it holds fits, a scroll that took drags only while there was more to
/// scroll would let the pull go at once, the sheet settling back to its
/// rest under the finger.
class SheetScroll extends ScrollController {
  SheetScroll(this.sheet, {this.holdsSheet});

  final SheetMoves sheet;

  /// A pull begun above a thread's keyboard can scroll its content, but
  /// belongs to the keyboard before it can take the sheet down with it.
  final bool Function()? holdsSheet;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    sheet: sheet,
    holdsSheet: holdsSheet,
    physics: AlwaysScrollableScrollPhysics(parent: physics),
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    debugLabel: debugLabel,
  );
}

/// Where what scrolls in a sheet is scrolled. Each move of a pull goes by
/// its own way, whatever the pull did before: down, it brings what it holds
/// to its top, then takes the sheet down with the finger, in the same move;
/// up, it takes the sheet back to its place and up while it rises, then
/// scrolls what it holds. Let go with the sheet on its way, the sheet
/// settles or closes as a swipe of it does, at the pull's speed when the
/// sheet had its last move, else from rest, what it holds taking the speed.
class _SheetScrollPosition extends ScrollPositionWithSingleContext
    with WheelGlidePosition
    implements FollowsPulls {
  _SheetScrollPosition({
    required this.sheet,
    required this.holdsSheet,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  final SheetMoves sheet;

  /// Whether the pull going on has moved the sheet, and whether its last
  /// move did.
  var _movedSheet = false;
  var _sheetLast = false;

  /// How far the sheet was pulled up as this was laid out last.
  late double _pulledAt = sheet.pulled;
  final bool Function()? holdsSheet;
  // A drag started over the keyboard takes its first direction before it
  // decides whether the sheet can move.
  bool? _held = false;

  /// A pull down always moves something, the sheet once what it holds is at
  /// its top; one up, the sheet while it rises.
  @override
  bool followsPull(double by) =>
      by > 0 || pixels < maxScrollExtent || sheet.moving || sheet.rises;

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _movedSheet = _sheetLast = false;
    _held = holdsSheet?.call() == true ? null : false;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    if (_held ??= delta > 0) return _scroll(delta);
    if (delta < 0) {
      final left = sheet.moving || sheet.rises ? _moveSheet(delta) : delta;
      if (left < 0) _scroll(left);
      return;
    }
    final toTop = pixels - minScrollExtent;
    if (toTop <= 0) {
      _moveSheet(delta);
      return;
    }
    // How far the pull takes what it holds, less than the finger moves while
    // it comes back from past its foot, as an iPhone's bounce does; once
    // it's back, a pixel for a pixel.
    final past = physics.applyPhysicsToUserOffset(this, delta) - toTop;
    if (past <= 0) return _scroll(delta);
    _sheetLast = false;
    updateUserScrollDirection(ScrollDirection.forward);
    setPixels(minScrollExtent);
    _moveSheet(past);
  }

  /// Moves the sheet by [delta] of the pull, and returns what of it the
  /// sheet doesn't take.
  double _moveSheet(double delta) {
    _movedSheet = _sheetLast = true;
    return sheet.follow(delta);
  }

  /// Scrolls what it holds by [delta] of the pull.
  void _scroll(double delta) {
    _sheetLast = false;
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    final settles = _movedSheet && sheet.moving;
    final sheetLast = _sheetLast;
    _movedSheet = _sheetLast = false;
    if (!settles) return super.goBallistic(velocity);
    // The scroll's velocity runs up the menu; the sheet's, down the screen.
    sheet.let(sheetLast ? -velocity : 0);
    if (sheetLast) {
      goIdle();
    } else {
      super.goBallistic(velocity);
    }
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    _pulledAt = sheet.pulled;
    return applied;
  }

  /// The sheet going down from where it's pulled up takes its room from the
  /// foot of what it holds: the line at its top stays there, in a thread on
  /// its foot too, which follows its foot as something comes in and as the
  /// keyboard moves.
  @override
  bool correctForNewDimensions(
    ScrollMetrics oldPosition,
    ScrollMetrics newPosition,
  ) =>
      (sheet.pulled < _pulledAt && !newPosition.outOfRange) ||
      super.correctForNewDimensions(oldPosition, newPosition);
}

/// A menu's panel (app.css's `.menu`): the surface, outlined and floating.
/// Its items scroll when they need more room than it has, as over a
/// keyboard. In the phone's sheet it spans the screen, which gives it its
/// width, with its top corners rounded, and a pull past its items' top takes
/// the sheet down. There it is at the phone's sizes (L128): its grab on top,
/// [sheetTitle] under it, its items' words [SheetSizes.side] from its sides
/// and its foot [SheetSizes.overBar] over the system's bar. The keyboard goes
/// through its items ([MenuKeys]).
class MenuPanel extends StatelessWidget {
  const MenuPanel({
    super.key,
    this.width,
    this.least = 216,
    this.sheetTitle,
    this.raised = true,
    this.outlined = true,
    required this.children,
  });

  /// Whether it floats on its shadow, as a menu does; one that doesn't
  /// stands where it is drawn, on its line alone, as a new chat's card in
  /// its chat area (design page 70's `.ncard.inl`; A262).
  final bool raised;

  /// Its surface's width, as the page gives a menu's, or as wide as its
  /// widest item, from [least]. Its line goes around it, as the page's
  /// outline does. The desktop's alone: in the phone's sheet, it spans the
  /// sheet (L357).
  final double? width;

  /// The narrowest its surface goes: 216, as app.css's menus; 0 for one
  /// as wide as the field it drops from, however narrow (page 28's
  /// `.mres`).
  final double least;

  /// Its title in the phone's sheet, over its items, as ⋮'s chat's name
  /// (design page 21, A menu); none on the desktop.
  final Widget? sheetTitle;

  final List<Widget> children;

  /// Whether it stands on its own ground, outlined; else bare, its items on
  /// what holds it, which scrolls them and has the phone's sheet's grab and
  /// foot, as New chat's card in Ask an agent's sheet, whose box above
  /// and line below frame it (page 98's n35; A392, A472).
  final bool outlined;

  /// How thick its line is.
  static const _line = 1.0;

  /// The room around its items, inside its line, so that they stand 6 in
  /// from its edge (page 59, section 4).
  static const _room = 5.0;

  /// The room between the sheet's sides and its items, whose own padding
  /// takes their words the rest of [SheetSizes.side] in.
  static const _sheetInset = 8.0;

  /// The corners of what stands among its items, in the phone's [sheet]
  /// or the desktop's menu, [further] in than they do, as a field: its own
  /// less how far in from its edge that stands (look.md, *Corners*). Its
  /// items' own are 6 in its 12, or 8 in the phone's sheet's 16.
  static double cornerOf({required bool sheet, double further = 0}) => sheet
      ? Radii.inside(Radii.sheet, _sheetInset + further)
      : Radii.inside(Radii.float, _room + _line + further);

  /// How far a part that isn't an item stands its words in from the
  /// panel's room, so that they line up with its items': as an item's
  /// padding is, in [context]'s menu or sheet.
  static double wordsInset(BuildContext context) =>
      _Sheet.of(context) != null ? SheetSizes.side - _sheetInset : 8;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = _Sheet.of(context);
    Widget items = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sheet != null)
          if (sheetTitle case final title?)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: SheetSizes.side - _sheetInset,
              ),
              child: title,
            ),
        ...children,
      ],
    );
    items = MenuHeld.panel(context, items);
    // Its rows' hovers go by its ground (L512).
    if (outlined) items = StandingOn(raised: true, child: items);
    if (width == null) items = IntrinsicWidth(child: items);
    if (!outlined) {
      return Container(
        width: switch (width) {
          final width? => width + 2 * _line,
          null => null,
        },
        constraints: BoxConstraints(minWidth: least + 2 * _line),
        // In the phone's sheet its words' own inset is their room.
        padding: sheet != null ? EdgeInsets.zero : const EdgeInsets.all(_room),
        child: _worded(palette, sheet: sheet != null, child: items),
      );
    }
    // In the phone's sheet, not the screen's own scroll, whose controller
    // would move it too, as a tap on the status bar does on iOS, but the
    // sheet's.
    // There, fading at its foot while more stands below (A96).
    items = SheetFade(
      on: sheet != null,
      child: GlideScrollView(
        bars: sheet == null ? BarsAt.both : BarsAt.none,
        controller: sheet?.scroll,
        child: items,
      ),
    );
    return Container(
      // In the phone's sheet, the sheet's whole width, whatever it's given,
      // as every sheet spans the screen (phone.md, *Sheets at the phone's
      // own sizes*), even under what loosens it, as the new chat's card's
      // stack does (L357).
      width: switch ((sheet, width)) {
        (_?, _) => double.infinity,
        (null, final width?) => width + 2 * _line,
        (null, null) => null,
      },
      constraints: BoxConstraints(minWidth: least + 2 * _line),
      // In the phone's sheet, its ground runs under the system's bar at the
      // screen's foot.
      padding: sheet != null
          ? EdgeInsets.fromLTRB(
              _sheetInset,
              0,
              _sheetInset,
              SheetSizes.overBar + MediaQuery.paddingOf(context).bottom,
            )
          : const EdgeInsets.all(_room),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: sheet != null
            ? const BorderRadius.vertical(top: Radius.circular(Radii.sheet))
            : BorderRadius.circular(Radii.float),
        // In the phone's sheet, raised on its shadow alone, as every sheet is
        // (page 21's `.sh`), its words [SheetSizes.side] from its edge.
        border: sheet != null
            ? null
            : PixelBorder.allOf(context, color: palette.line, width: _line),
        boxShadow: raised ? Shadows.float(Theme.of(context).brightness) : null,
      ),
      child: _worded(
        palette,
        sheet: sheet != null,
        // Its grab stays on top as its items scroll.
        child: sheet != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SheetGrab.onTop,
                  Flexible(child: items),
                ],
              )
            : items,
      ),
    );
  }

  /// [child] in its words' ink, at a menu's size, or the phone's [sheet]'s.
  static Widget _worded(
    Palette palette, {
    required bool sheet,
    required Widget child,
  }) => DefaultTextStyle.merge(
    style: TextStyle(
      fontSize: sheet ? SheetSizes.words : FontSizes.s,
      color: palette.ink,
    ),
    child: child,
  );
}

/// The phone's sheets' sizes, as its lists are (phone.md, *Sheets at the
/// phone's own sizes*; design page 21's `.sh`; L128): rows 48 px high, words
/// at 15 px, icons at 20 px, 20 px at a sheet's sides, 12 px under its grab
/// and 24 px over the system's bar, its title at 17 px and a picker's tabs
/// 40 px high.
abstract final class SheetSizes {
  static const row = 48.0;
  static const words = 15.0;
  static const glyph = 20.0;
  static const side = 20.0;
  static const underGrab = 12.0;
  static const overBar = 24.0;
  static const title = 17.0;
  static const tabs = 40.0;

  /// How tall a [row] stands under [context], as tall as its words need
  /// where the phone's text is larger ([TextSize]).
  static double rowIn(BuildContext context) =>
      TextSize.box(context, row, fontSize: words);

  /// The room above the grab, at the sheet's top.
  static const overGrab = 8.0;

  /// The room between an item's glyph and its words.
  static const glyphGap = 16.0;
}

/// A sheet's title on the phone (design page 21's `.sh-h`): [title] at
/// [SheetSizes.title], [under] it muted when given, then [line], one that
/// comes and goes, and [trailing] at the row's end, at least 40 px high, 4 px
/// over what follows.
class SheetTitle extends StatelessWidget {
  const SheetTitle({
    super.key,
    required this.title,
    this.under,
    this.line,
    this.trailing = const [],
  });

  /// How large its words under its title stand.
  static const underSize = 13.0;

  final Widget title;
  final TextSpan? under;
  final Widget? line;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DefaultTextStyle.merge(
                    // Whole on a second line where the phone's text is larger.
                    maxLines: TextSize.larger(context) ? 2 : 1,
                    softWrap: TextSize.larger(context),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: SheetSizes.title,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: palette.ink,
                    ),
                    child: RouteTitle(child: title),
                  ),
                  if (under case final under?)
                    Text.rich(
                      under,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: underSize,
                        height: 1.3,
                        color: palette.ink3,
                      ),
                    ),
                  ?line,
                ],
              ),
            ),
            ...trailing,
          ],
        ),
      ),
    );
  }
}

/// A popover's panel (app.css's `.pop`): the surface, outlined and floating
/// as a menu's, with room around what it holds, each part 8 px from the
/// next, which scrolls when it needs more room than it has. In the phone's
/// sheet it spans the screen, which gives it its width, with its top corners
/// rounded.
class PopPanel extends StatelessWidget {
  const PopPanel({super.key, required this.width, required this.children});

  /// Its width, as the page gives it. Its line goes around it, as the page's
  /// outline does.
  final double width;

  final List<Widget> children;

  /// How thick its line is.
  static const _line = 1.0;

  /// The room between its parts.
  static const gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = _Sheet.of(context);
    // In the phone's sheet, fading at its foot while more stands below
    // (A96).
    final parts = StandingOn(
      raised: true,
      child: SheetFade(
        on: sheet != null,
        child: GlideScrollView(
          bars: sheet == null ? BarsAt.both : BarsAt.none,
          controller: sheet?.scroll,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, part) in children.indexed) ...[
                if (index > 0) const SizedBox(height: gap),
                part,
              ],
            ],
          ),
        ),
      ),
    );
    return Container(
      width: sheet != null ? null : width + 2 * _line,
      // In the phone's sheet, at the phone's sizes under its grab, its
      // ground runs under the system's bar at the screen's foot (L128).
      padding: sheet != null
          ? EdgeInsets.fromLTRB(
              SheetSizes.side,
              0,
              SheetSizes.side,
              SheetSizes.overBar + MediaQuery.paddingOf(context).bottom,
            )
          : const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: sheet != null
            ? const BorderRadius.vertical(top: Radius.circular(Radii.sheet))
            : BorderRadius.circular(Radii.float),
        // In the phone's sheet, raised on its shadow alone (page 21's `.sh`).
        border: sheet != null
            ? null
            : PixelBorder.allOf(context, color: palette.line, width: _line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontSize: sheet != null ? SheetSizes.words : FontSizes.m,
          color: palette.ink,
        ),
        child: sheet != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SheetGrab.onTop,
                  Flexible(child: parts),
                ],
              )
            : parts,
      ),
    );
  }
}

/// A popover's sheet's panel ([Popover.sheetWidth]; app.css's `.sheet`):
/// on the desktop the surface, [width] wide with its line inside it,
/// rounded and floating, [padding] around what it holds; in the phone's
/// sheet as wide as the screen, its top corners rounded, its grab on top,
/// and what it holds at the phone's sizes (L128): [phoneSides] from its
/// sides, [SheetSizes.underGrab] under its grab and [SheetSizes.overBar]
/// over the system's bar, its ground under that bar at the screen's foot.
/// Its words wrap, whatever the bar, the row or the name it opened from
/// cuts to one line. What's new is one, and so is Pause all's. [onPage], it
/// stands on the page's ground on the desktop, as round 4's Go to (`.pk`)
/// does; and with a [line] of its own, as Post's card, which stands over code
/// in use.
class SheetPanel extends StatelessWidget {
  const SheetPanel({
    super.key,
    required this.width,
    required this.padding,
    this.phoneSides = SheetSizes.side,
    this.onPage = false,
    this.line,
    this.fills = false,
    this.tight = false,
    required this.child,
  });

  final double width;
  final EdgeInsets padding;

  /// Whether what it holds takes all the room it can in the phone's sheet, as
  /// a box you write in does where a keyboard leaves it little: its grab goes
  /// out of sight, and the room under it is [tightFoot] (L686).
  final bool tight;

  /// The room a [tight] sheet keeps under what it holds.
  static const tightFoot = 2.0;

  /// Whether it stands on the page's ground on the desktop, else the
  /// surface's.
  final bool onPage;

  /// The colour of its line on the desktop; a line's unless given.
  final Color? line;

  /// The room at its sides in the phone's sheet: [SheetSizes.side], or
  /// less for what stands its own words further in, as What's new's
  /// timeline does.
  final double phoneSides;

  /// Whether [child] is at least as tall as the phone's sheet has grown
  /// ([Popover.growSheet]), as one whose foot stays at the sheet's own;
  /// else it takes the height it needs, at the sheet's top.
  final bool fills;

  final Widget child;

  /// How thick its line is on the desktop.
  static const _line = 1.0;

  /// The corners of a row of a panel [padding]ed so, standing at its
  /// room's edge, in [context]'s sheet or on the desktop: its own less how
  /// far in the row stands, past its line and [padding], or the phone's
  /// [phoneSides] (look.md, *Corners*).
  static double rowCorner(
    BuildContext context, {
    required EdgeInsets padding,
    double phoneSides = SheetSizes.side,
  }) => _Sheet.of(context) != null
      ? Radii.inside(Radii.sheet, phoneSides)
      : Radii.inside(Radii.float, _line + padding.left);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = _Sheet.of(context) != null;
    final onPage = this.onPage && !phone;
    return Semantics(
      container: true,
      child: Container(
        width: phone ? null : width,
        padding: phone
            ? EdgeInsets.fromLTRB(
                phoneSides,
                0,
                phoneSides,
                // Over a keyboard that leaves a short window little, half of
                // it, so that a box and its buttons stand whole (L647).
                tight
                    ? tightFoot
                    : MediaQuery.viewInsetsOf(context).bottom > 0 &&
                          inShortWindow(context)
                    ? SheetSizes.overBar / 2
                    : SheetSizes.overBar + MediaQuery.paddingOf(context).bottom,
              )
            : padding,
        decoration: BoxDecoration(
          color: onPage ? palette.page : palette.surface,
          borderRadius: phone
              ? const BorderRadius.vertical(top: Radius.circular(Radii.sheet))
              : BorderRadius.circular(Radii.float),
          border: phone
              ? null
              : PixelBorder.allOf(
                  context,
                  color: line ?? palette.line,
                  width: _line,
                ),
          boxShadow: palette.shadow2,
        ),
        child: DefaultTextStyle(
          style: DefaultTextStyle.of(context).style,
          // Its rows' hovers go by its ground (L512).
          child: StandingOn(
            raised: !onPage,
            child: !phone
                ? child
                : fills
                ? Stack(
                    fit: StackFit.passthrough,
                    children: [
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: SheetGrab.onTop,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          top: SheetGrab.onTopHeight,
                        ),
                        child: child,
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Fold(
                        cutsOpen: false,
                        child: tight ? null : SheetGrab.onTop,
                      ),
                      Flexible(child: child),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A sheet's head (app.css's `.sheet h4`): its [glyph], then its [title]
/// in the large type, ending in … where the sheet holds no more; in the
/// phone's sheet at the phone's sizes, its glyph at an icon's, in the
/// second ink, and its title at a sheet's title's (design page 68's
/// `.nt .h`). Delete's, New team's and Save as a template's. One with no
/// glyph is its title alone, as the Collaborators list's (design page 98's
/// `.sheet.cl h4`).
class SheetHead extends StatelessWidget {
  const SheetHead({super.key, this.glyph, required this.title});

  final GlyphData? glyph;
  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    return Row(
      spacing: sheet ? 12 : 10,
      children: [
        if (glyph case final glyph?)
          Glyph(
            glyph,
            size: sheet ? SheetSizes.glyph : 14,
            color: sheet ? palette.ink2 : palette.ink,
          ),
        Expanded(
          child: RouteTitle(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: sheet ? SheetSizes.title : FontSizes.l,
                fontWeight: FontWeight.w600,
                height: Fonts.height,
                color: palette.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A menu's item (app.css's `.menu-i`): a check when it is the choice made,
/// or its [glyph], its words, and what else it holds at its end. Words
/// longer than the menu holds end in …. One with a glyph and nothing to do
/// is drawn off, dimmed, as a live page's Forward with nowhere to go
/// (design page 19's `.mi.off`). One [negative], as Delete, is in the
/// negative's ink, its glyph too (design page 17's `.menu-i.neg`). One with
/// a [detail] says it under its words, as +'s items do (design page 17's
/// `.menu.plus`), as tall as its two lines. One that is a place, as New
/// project's folders are, keeps its glyph chosen, its check at its end, on
/// the raised hover's ground, and its detail, a path, is in the mono font
/// (design page 17's round 2's `.fo`). One with a [lead] draws it where
/// its glyph stands, as a project's Colour… its swatch. One [gold] stands
/// on the accent, as Send notes does while notes wait to go, wherever it
/// stands (small/p1 A; A205).
class MenuItem extends StatefulWidget {
  const MenuItem({
    super.key,
    required this.label,
    this.detail,
    this.chosen = false,
    this.glyph,
    this.lead,
    this.onTap,
    this.trailing,
    this.keys,
    this.negative = false,
    this.place = false,
    this.gold = false,
    this.whole = false,
  }) : _line = false;

  /// A line among the items that says what the menu can't offer yet, as
  /// New project's folders while they're on their way (agents.md): [lead]
  /// where an item's glyph stands, at its size, and its words muted. It
  /// takes no tap.
  const MenuItem.line({super.key, required this.label, this.lead})
    : detail = null,
      chosen = false,
      glyph = null,
      onTap = null,
      trailing = null,
      keys = null,
      negative = false,
      place = false,
      gold = false,
      whole = false,
      _line = true;

  final String label;

  /// How tall an item with no [detail] is: a sheet's row in the phone's
  /// sheet (L128), as tall as its words need where its text is larger
  /// ([TextSize]).
  static double heightOf(BuildContext context) => Popover.inSheet(context)
      ? SheetSizes.rowIn(context)
      : TextSize.box(context, 28, fontSize: FontSizes.m);

  /// How big its glyph is, and the room between it and its words.
  static double _glyphOf({required bool sheet}) =>
      sheet ? SheetSizes.glyph : 14.0;
  static double _glyphGapOf({required bool sheet}) =>
      sheet ? SheetSizes.glyphGap : 8;

  /// How far in from its side its words start: past its inset, its
  /// glyph's room and the room after it, as what stands in line with them
  /// reads it, as a dropdown's still bars.
  static double wordsStartOf(BuildContext context) {
    final sheet = Popover.inSheet(context);
    return MenuPanel.wordsInset(context) +
        _glyphOf(sheet: sheet) +
        _glyphGapOf(sheet: sheet);
  }

  /// What a line, or an item, draws where an item's glyph stands, as big as
  /// [size].
  final Widget Function(double size)? lead;

  /// Whether it is a line that says something rather than an item.
  final bool _line;

  /// What it does, in a line of its own under [label], muted.
  final String? detail;

  /// Whether it is a place, its [detail] a path.
  final bool place;

  /// Whether it does what can't be undone, in the negative's ink.
  final bool negative;

  /// Whether it stands on the accent's gold, 12% of the ink mixed in on
  /// hover, as a primary button does, its glyph, its words and its key in
  /// the ink drawn on it.
  final bool gold;

  /// Whether it is the choice made: checked, on the accent's tint, which the
  /// hover's ground comes in under, and selected for a screen reader.
  final bool chosen;

  /// What it does, drawn where a check goes, in the third ink.
  final GlyphData? glyph;

  final VoidCallback? onTap;

  final Widget? trailing;

  /// Whether its words stand whole in the phone's sheet, on as many lines as
  /// they need, rather than end in …, as one of a few choices each said in a
  /// sentence does: Machine's *Keep it awake* on a narrow phone, or with its
  /// text larger (A668).
  final bool whole;

  /// The key that does what it does, beside its words on the desktop,
  /// written as its control's tip writes it ([keyName]; navigation.md,
  /// *Doors, menus and keys*, rule 5). The phone's sheet names none.
  final SingleActivator? keys;

  @override
  State<MenuItem> createState() => _MenuItemState();
}

class _MenuItemState extends State<MenuItem> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) => MenuEntry(
    label: widget.label,
    onPress: widget.onTap,
    child: Builder(builder: _drawn),
  );

  Widget _drawn(BuildContext context) {
    final palette = Palette.of(context);
    final tappable = widget.onTap != null;
    final off = !tappable && widget.glyph != null;
    final detail = widget.detail;
    // In the phone's sheet, at the phone's sizes (L128).
    final sheet = Popover.inSheet(context);
    final whole = widget.whole && sheet;
    final words = Text(
      widget.label,
      maxLines: whole ? null : 1,
      softWrap: whole,
      overflow: whole ? null : TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: widget.chosen ? FontWeight.w500 : null,
        color: off
            ? palette.ink4
            : widget.gold
            ? palette.onAccent
            : widget.negative
            ? palette.negative
            : widget._line
            ? palette.ink3
            : null,
      ),
    );
    final label = whole ? words : WholeLine(child: words);
    // Room over and under its words, where it stands as tall as they need.
    final grows = detail != null || whole;
    final glyphSize = MenuItem._glyphOf(sheet: sheet);
    return TouchTarget(
      active: tappable,
      // Inside its touch, which is a node of its own on the phone and takes
      // what the item says of itself, as [Control]'s does.
      child: Semantics(
        button: tappable ? true : null,
        focused: MenuEntry.focusedOf(context),
        onTap: widget.onTap,
        child: MouseRegion(
          cursor: tappable ? SystemMouseCursors.click : MouseCursor.defer,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            excludeFromSemantics: true,
            child: StateFade(
              on: tappable && MenuEntry.litOf(context, hovered: _hovered),
              builder: (context, t, row) => Container(
                height: grows ? null : MenuItem.heightOf(context),
                // With a detail, or its words whole, in the phone's sheet, a
                // sheet's row at the least.
                constraints: grows && sheet
                    ? const BoxConstraints(minHeight: SheetSizes.row)
                    : null,
                padding: EdgeInsets.symmetric(
                  horizontal: MenuPanel.wordsInset(context),
                  vertical: grows ? 7 : 0,
                ),
                decoration: BoxDecoration(
                  color: widget.gold
                      ? Color.lerp(
                          palette.accent,
                          Color.lerp(palette.accent, palette.ink, .12),
                          t,
                        )
                      // The choice made shows its light too: its tint over the
                      // hover's ground, or, a place, whose ground that is, 12%
                      // of the ink mixed in, as on gold.
                      : widget.chosen && widget.place
                      ? Color.lerp(palette.hoverRaised, palette.ink, .12 * t)
                      : widget.chosen
                      ? Color.alphaBlend(
                          palette.accentSoft,
                          palette.hoverRaised.withValues(
                            alpha: palette.hoverRaised.a * t,
                          ),
                        )
                      : palette.hoverRaised.withValues(
                          alpha: palette.hoverRaised.a * t,
                        ),
                  borderRadius: BorderRadius.circular(
                    MenuPanel.cornerOf(sheet: sheet),
                  ),
                ),
                child: row,
              ),
              child: Row(
                crossAxisAlignment: detail == null || widget.place
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Padding(
                    // Beside its words' first line, with a detail under them.
                    padding: EdgeInsets.only(
                      top: detail == null || widget.place ? 0 : 2,
                    ),
                    child: SizedBox.square(
                      dimension: glyphSize,
                      child: switch ((
                        widget.lead,
                        widget.chosen && !widget.place,
                        widget.glyph,
                      )) {
                        (final lead?, _, _) => lead(glyphSize),
                        (_, true, _) => Glyph(
                          Glyphs.check,
                          size: glyphSize,
                          color: palette.ink,
                        ),
                        (_, false, final glyph?) => Glyph(
                          glyph,
                          size: glyphSize,
                          color: off
                              ? palette.ink4
                              : widget.gold
                              ? palette.onAccent
                              : widget.negative
                              ? palette.negative
                              : palette.ink3,
                        ),
                        _ => null,
                      },
                    ),
                  ),
                  SizedBox(width: MenuItem._glyphGapOf(sheet: sheet)),
                  // The check, for a screen reader: the item reads as selected,
                  // as a chosen tab does. One without it reads as before.
                  Expanded(
                    child: Semantics(
                      selected: widget.chosen ? true : null,
                      child: detail == null
                          ? label
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 1,
                              children: [
                                label,
                                WholeLine(
                                  child: Text(
                                    detail,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.ellipsis,
                                    // At the phone's size in its sheet
                                    // (design page 68's `.it small`).
                                    style: TextStyle(
                                      fontFamily: widget.place
                                          ? Fonts.mono
                                          : null,
                                      fontSize: sheet
                                          ? FontSizes.s
                                          : FontSizes.xs,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  if (widget.keys case final keys? when !sheet)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: KeyWords(
                        keys,
                        style: TextStyle(
                          fontSize: 11.5,
                          // On gold, the tint of its words, as a grounded
                          // button's key.
                          color: widget.gold
                              ? palette.onAccent.withValues(
                                  alpha: palette.onAccent.a * .62,
                                )
                              : palette.ink3,
                        ),
                      ),
                    ),
                  ?widget.trailing,
                  if (widget.place && widget.chosen)
                    Glyph(Glyphs.check, size: glyphSize, color: palette.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of a [MenuButtonsRow]'s buttons: its [glyph], its [label], which its
/// tip and screen readers say, with the [keys] that do what it does, and
/// what it does.
@immutable
class MenuButton {
  const MenuButton({
    required this.glyph,
    required this.label,
    this.keys,
    required this.onTap,
  });

  final GlyphData glyph;
  final String label;
  final SingleActivator? keys;
  final VoidCallback onTap;
}

/// A menu's row of buttons that are their icons alone, after its word, as a
/// chat's New: a thread, a page and a terminal (design page 118's `.nw`;
/// agents.md, *A chat's menu*). [label] stands muted where its items'
/// glyphs do, and [buttons] at its end, each with its tip: its name and the
/// key that does it ([MenuButton]; navigation.md, *Doors, menus and keys*,
/// rule 1). In the phone's sheet each is a thumb's size, on the page's
/// ground, as far from the sheet's end as its items' glyphs are from its
/// start.
class MenuButtonsRow extends StatelessWidget {
  const MenuButtonsRow({super.key, required this.label, required this.buttons});

  final String label;
  final List<MenuButton> buttons;

  /// How tall it is, as drawn: a thumb's button and its room in the
  /// phone's sheet.
  static double _heightOf({required bool sheet}) => sheet ? 52 : 32;

  /// Each button's size, a thumb's in the phone's sheet.
  static Size _buttonOf({required bool sheet}) =>
      sheet ? const Size(48, 44) : const Size.square(28);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    final inset = MenuPanel.wordsInset(context);
    return Container(
      height: _heightOf(sheet: sheet),
      padding: EdgeInsetsDirectional.only(start: inset, end: sheet ? inset : 2),
      child: Row(
        spacing: sheet ? 8 : 2,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.ink3),
            ),
          ),
          for (final button in buttons)
            _MenuRowButton(
              button: button,
              size: _buttonOf(sheet: sheet),
            ),
        ],
      ),
    );
  }
}

/// A [MenuButtonsRow]'s [button], at [size]: its glyph on no ground until
/// hovered on the desktop, on the page's in the phone's sheet.
class _MenuRowButton extends StatelessWidget {
  const _MenuRowButton({required this.button, required this.size});

  final MenuButton button;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sheet = Popover.inSheet(context);
    return MenuEntry(
      label: button.label,
      onPress: button.onTap,
      child: Control(
        onTap: button.onTap,
        label: button.label,
        tip: button.label,
        keys: button.keys,
        tipOnPhone: true,
        builder: (context, look, _) => Container(
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            color: sheet
                ? Color.lerp(palette.page, palette.hoverRaised, look.hover)
                : palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * look.hover,
                  ),
            borderRadius: BorderRadius.circular(Radii.control(size.height)),
          ),
          child: Center(
            child: Glyph(
              button.glyph,
              size: sheet ? SheetSizes.glyph : 14,
              color: Color.lerp(palette.ink2, palette.ink, look.hover),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sheet's grab at its top (app.css's `.grab`): a bar 36 px wide and 4
/// tall, in the second line's colour, with [margin] above and under it.
class SheetGrab extends StatelessWidget {
  const SheetGrab({super.key, required this.margin});

  /// At a sheet's top, [SheetSizes.overGrab] under its edge and
  /// [SheetSizes.underGrab] over what it holds (L128).
  static const onTop = SheetGrab(
    margin: EdgeInsets.only(
      top: SheetSizes.overGrab,
      bottom: SheetSizes.underGrab,
    ),
  );

  /// How tall it stands there, its room and all.
  static const onTopHeight =
      SheetSizes.overGrab + _height + SheetSizes.underGrab;
  static const _height = 4.0;

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin,
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.of(context).line2,
          borderRadius: BorderRadius.circular(Radii.round),
        ),
        child: const SizedBox(width: 36, height: _height),
      ),
    ),
  );
}

/// What scrolls in a phone's sheet, [child], fading out at its foot while
/// more of it stands below, the fade shorter as less does (phone.md, *A
/// sheet pulls up*; page 21's `.sh-list.fade`), [on] the phone's sheet;
/// elsewhere, as on the desktop, as it is, but for a long team's strip,
/// which fades on it too (L599). What stands on another [ground] than the
/// sheet's fades into that, as a role's instructions on their well (page
/// 68's `.instr`).
class SheetFade extends StatefulWidget {
  const SheetFade({
    super.key,
    this.on = true,
    this.ground,
    required this.child,
  });

  final bool on;

  /// What it stands on: the sheet's surface unless given.
  final Color? ground;

  final Widget child;

  /// How far up from its foot it fades.
  static const fade = 56.0;

  @override
  State<SheetFade> createState() => _SheetFadeState();
}

class _SheetFadeState extends State<SheetFade> {
  /// How far up from its foot it fades, as what stands below it was last
  /// heard: whole while more than that does, so that a scroll that leaves
  /// it whole builds nothing (A178).
  var _fade = 0.0;

  bool _heard(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      final below = metrics.hasContentDimensions ? metrics.extentAfter : 0.0;
      final fade = math.min(SheetFade.fade, below);
      if (fade != _fade) setState(() => _fade = fade);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    final fade = _fade;
    final ground = widget.ground ?? Palette.of(context).surface;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) =>
          _heard(notification.metrics, notification.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) =>
            _heard(notification.metrics, notification.depth),
        // The fade painted over it in the sheet's ground, which it stands
        // on, rather than masked out of it: a mask draws all of it into a
        // layer of its own each frame it moves, which the phone's raster
        // pays for (A178).
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: fade,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [ground, ground.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A thing's menu as [MenuPanel] holds it: its items [groups] in their
/// order, a line between each two that hold any (navigation.md, *Doors,
/// menus and keys*, rule 2).
List<Widget> menuGroups(List<List<Widget>> groups) => [
  for (final (index, group)
      in groups.where((each) => each.isNotEmpty).indexed) ...[
    if (index > 0) const MenuDivider(),
    ...group,
  ],
];

/// [child], a row whose right-click opens its thing's menu under the
/// pointer, and on the phone a long press, its sheet (navigation.md, *Doors,
/// menus and keys*, rule 2), the menu its ⋯ opens: [menu], given how many
/// times it was asked for, which it opens on as that changes
/// ([Popover.openOn]), stands where the pointer was, under it, or over it,
/// its foot there, where it doesn't fit under it whole
/// ([FloatBelow.atPointer]; L512): a [Popover] it builds floats so,
/// whatever it was given to float under a control. It is built on its
/// first ask, opening in that frame, and stays built for the next
/// ([AskedFor]; A318). On a phone, the screen the row is in holds it, or the
/// sheet, not the row ([RowMenus]). With [enabled] false, neither does
/// anything.
///
/// What [menu]'s items do, they do by the [WidgetRef] it's given, which
/// stands as long as the menu does: never by one of the row's, or of the list
/// it is in, either of which can go from under an open menu.
class RightClickMenu extends HookConsumerWidget {
  const RightClickMenu({
    super.key,
    required this.menu,
    required Widget this.child,
    this.enabled = true,
  }) : buildRow = null;

  /// Gives a row control its own long-press action, beside its tap action.
  const RightClickMenu.forRow({
    super.key,
    required this.menu,
    required Widget Function(VoidCallback? openMenu) this.buildRow,
    this.enabled = true,
  }) : child = null;

  final Widget Function(BuildContext context, WidgetRef ref, int asked) menu;
  final Widget? child;
  final bool enabled;
  final Widget Function(VoidCallback? openMenu)? buildRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = useState<Offset?>(null);
    final asked = useState(0);
    // How many of its asks its menu has been built for: each opens it once,
    // so that a menu that goes with what the row does, and comes back with
    // it, waits for the next.
    final answered = useRef(0);
    final row = useMemoized(Object.new);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final screen = phone ? RowMenus._of(context) : null;
    // While its menu is the screen's last, it shows what the row says now.
    if (enabled) screen?._again(row, () => _onScreen(context, screen));
    void ask(Offset where) {
      if (screen != null) return screen._ask(row, _onScreen(context, screen));
      at.value = where;
      asked.value++;
    }

    final longPress = enabled && phone;
    final buildRow = this.buildRow;
    final openMenu = longPress ? () => ask(Offset.zero) : null;
    final target = GestureDetector(
      onSecondaryTapUp: enabled
          ? (details) => ask(details.localPosition)
          : null,
      onLongPressStart: longPress && buildRow == null
          ? (details) => ask(details.localPosition)
          : null,
      excludeFromSemantics: true,
      child: OwnMenu.at(
        context,
        onOpen: enabled ? () => ask(Offset.zero) : null,
        child: buildRow == null ? child! : buildRow(openMenu),
      ),
    );
    final before = answered.value;
    answered.value = asked.value;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The same row opens the item on tap and offers its context menu.
        Semantics(
          onLongPress: buildRow == null ? openMenu : null,
          customSemanticsActions: enabled && !phone
              ? {
                  const CustomSemanticsAction(label: 'Open menu'): () =>
                      ask(Offset.zero),
                }
              : null,
          child: target,
        ),
        // Nothing of it until its first ask, as a list has one on each row.
        if (enabled && screen == null && asked.value > 0)
          Positioned(
            left: at.value?.dx ?? 0,
            top: at.value?.dy ?? 0,
            child: _AtPointer(
              at: true,
              child: AskedFor(
                before: before,
                asked: asked.value,
                builder: (context, asked) => menu(context, ref, asked),
              ),
            ),
          ),
      ],
    );
  }

  /// Its menu as [screen] builds it, by a [WidgetRef] of the screen's: in the
  /// themes its row has, and under the gate of the view its row is in.
  Widget Function(BuildContext context, int asked) _onScreen(
    BuildContext context,
    _RowMenusState screen,
  ) {
    final themes = InheritedTheme.capture(from: context, to: screen.context);
    final gate = context
        .getInheritedWidgetOfExactType<PointerGateScope>()
        ?.gate;
    return (_, asked) {
      final menu = themes.wrap(
        Consumer(builder: (context, ref, _) => this.menu(context, ref, asked)),
      );
      return gate == null ? menu : PointerGateScope(gate: gate, child: menu);
    };
  }
}

/// Holds, over [child], a phone's screen or its sheet, the menu a long press
/// last asked for on one of its rows ([RightClickMenu]), and the questions and
/// sheets its items open: the screen's, not the row's, so that they stand, and
/// still do what they say, once the row goes, as its chat is archived
/// elsewhere, or its whole list, as with the last of what you haven't posted
/// (loading.md, *Out of reach*; A570). It takes no room.
class RowMenus extends StatefulWidget {
  const RowMenus({super.key, required this.child});

  final Widget child;

  /// The screen or the sheet [context] is in, if it holds its rows' menus.
  static _RowMenusState? _of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_RowMenusIn>()?.screen;

  @override
  State<RowMenus> createState() => _RowMenusState();
}

class _RowMenusState extends State<RowMenus> {
  /// The row whose menu it holds, and the menu, given how many times one was
  /// asked for.
  Object? _row;
  Widget Function(BuildContext context, int asked)? _menu;
  var _asked = 0;

  /// A long press on [row] asks for its [menu].
  void _ask(
    Object row,
    Widget Function(BuildContext context, int asked) menu,
  ) => setState(() {
    _asked++;
    _row = row;
    _menu = menu;
  });

  /// [row] comes again, and its [menu] with it, where it's the one held:
  /// after this frame, as the screen can't be built from its row's build.
  void _again(
    Object row,
    Widget Function(BuildContext context, int asked) Function() menu,
  ) {
    if (!identical(row, _row)) return;
    final again = menu();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(row, _row)) setState(() => _menu = again);
    });
  }

  @override
  Widget build(BuildContext context) => _RowMenusIn(
    screen: this,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_menu case final menu?)
          Positioned(
            left: 0,
            top: 0,
            // Another row's is another, which its ask builds at once.
            child: AskedFor(
              key: ObjectKey(_row),
              before: 0,
              asked: _asked,
              builder: menu,
            ),
          ),
      ],
    ),
  );
}

/// Under a phone's screen that holds its rows' menus ([RowMenus]).
class _RowMenusIn extends InheritedWidget {
  const _RowMenusIn({required this.screen, required super.child});

  final _RowMenusState screen;

  @override
  bool updateShouldNotify(_RowMenusIn oldWidget) => false;
}

/// Whether what [RightClickMenu] builds under it stands at the pointer, as
/// its menu does, which a [Popover] under it floats from
/// ([FloatBelow.atPointer]); what floats in that menu is at none.
class _AtPointer extends InheritedWidget {
  const _AtPointer({required this.at, required super.child});

  final bool at;

  /// Whether a popover at [context] floats at the pointer.
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_AtPointer>()?.at ?? false;

  @override
  bool updateShouldNotify(_AtPointer oldWidget) => oldWidget.at != at;
}

/// What [builder] builds, given [asked], once [asked] has changed from what
/// it came with, or from [before], as it comes: nothing until then, so that a
/// menu or a sheet that waits for its ask costs nothing to build at rest
/// (A318). Built by that ask, a [Popover] in it that opens on it
/// ([Popover.openOn]) opens as it would have had it been built before, in
/// that frame; built, it stays.
class AskedFor extends StatefulWidget {
  const AskedFor({
    super.key,
    this.before,
    required this.asked,
    required this.builder,
  });

  /// How many times it was asked for.
  final int asked;

  /// How many times it had been asked for before it came; as many as [asked]
  /// for null. Fewer, it comes by its ask, as a row's menu does in what holds
  /// it ([RowMenus]).
  final int? before;

  final Widget Function(BuildContext context, int asked) builder;

  /// Whether [openOn] is the ask that built what [context] is in, in the
  /// frame it came, which it takes, so that no other opens on it: what
  /// opens otherwise than a [Popover] does, as a question at the phone's
  /// centre, opens on it so.
  static bool builtBy(BuildContext context, Object? openOn) =>
      _BuiltByAsk.take(context, openOn);

  @override
  State<AskedFor> createState() => _AskedForState();
}

class _AskedForState extends State<AskedFor> {
  /// The ask that built it, for the popover it opens to take in the frame it
  /// came in, and none from then on.
  final _ask = _Ask();

  var _built = false;

  @override
  void initState() {
    super.initState();
    _askedSince(widget.before ?? widget.asked);
  }

  @override
  void didUpdateWidget(AskedFor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _askedSince(oldWidget.asked);
  }

  /// Asked for since [before], it's built, if it isn't yet.
  void _askedSince(int before) {
    if (_built || widget.asked == before) return;
    _built = true;
    _ask.asked = widget.asked;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask.asked = null);
  }

  @override
  Widget build(BuildContext context) => _built
      ? _BuiltByAsk(ask: _ask, child: widget.builder(context, widget.asked))
      : const SizedBox.shrink();
}

/// The ask an [AskedFor] was built by, while it lasts.
class _Ask {
  int? asked;
}

/// Where an [AskedFor] was built by its ask, which the first popover built
/// under it that opens on that ask takes.
class _BuiltByAsk extends InheritedWidget {
  const _BuiltByAsk({required this.ask, required super.child});

  final _Ask ask;

  /// Whether [openOn] is the ask that built what [context] is in, in the
  /// frame it came, which it takes, so that no other popover opens on it.
  static bool take(BuildContext context, Object? openOn) {
    final ask = context.getInheritedWidgetOfExactType<_BuiltByAsk>()?.ask;
    if (ask == null || ask.asked == null || ask.asked != openOn) return false;
    ask.asked = null;
    return true;
  }

  @override
  bool updateShouldNotify(_BuiltByAsk oldWidget) => false;
}

/// The line between a menu's groups (app.css's `.menu hr`), standing in
/// from its sides. In the phone's sheet, in line with its items' glyphs,
/// [SheetSizes.side] from the sheet's sides, as the desktop's stands in
/// from the menu's (phone.md, *Sheets at the phone's own sizes*; the
/// owner's n3 on design page 118).
class MenuDivider extends StatelessWidget {
  const MenuDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return PixelLine(
      margin: Popover.inSheet(context)
          ? EdgeInsets.symmetric(
              vertical: 6,
              horizontal: MenuPanel.wordsInset(context),
            )
          : const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      color: Palette.of(context).line,
    );
  }
}
