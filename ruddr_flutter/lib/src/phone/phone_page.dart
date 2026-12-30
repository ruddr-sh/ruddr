import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../shell/in_turn.dart';
import '../shell/news.dart' show ThreadCover;
import '../theme/motion.dart';
import '../theme/tokens.dart' show Radii;
import '../widgets/ios_back_edge.dart';
import '../widgets/on_top.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/swipe_away.dart';
import '../widgets/swiped_back.dart';
import '../widgets/under_sheet.dart';
import '../widgets/zoom.dart';
import '../widgets/popover.dart' show RowMenus;

/// A screen in the phone's stack. One pushed from Home slides in from the
/// right over [duration], and back out as it goes (motion.md's Phone row);
/// Home itself, the first, takes none.
class PhonePage extends Page<void> {
  const PhonePage({
    required super.key,
    this.duration = Duration.zero,
    this.opaque = true,
    this.hidden = false,
    this.slides = true,
    this.comes = 0,
    this.onHidden,
    this.kept = false,
    this.onBack,
    this.opens,
    required this.child,
  });

  /// How long it takes to slide in or out: Motion's long one, which reduced
  /// motion makes instant.
  final Duration duration;

  /// Whether what's under it rests once it has slid in, unseen and still, as
  /// Home does under a chat. Otherwise what's under it goes on out of sight,
  /// laid out and moving as it would in sight, as a chat does under its
  /// agent's screen, so that what came to it meanwhile is there in full as
  /// Back takes the screen off.
  final bool opaque;

  /// Whether it is kept out of sight (A131): it goes as Back would take it
  /// off, sliding out, or at once as another screen takes its place
  /// ([slides]), and stays where it stands, hidden: still, unseen, taking
  /// no key or tap. As it shows again it slides in from there, as it did
  /// the first time, or shows at once under another sliding in.
  final bool hidden;

  /// Whether it slides as it is hidden or shows again; else at once.
  final bool slides;

  /// Which time it was opened again from further down the stack, each a
  /// higher one: it slides in anew, over what showed, as it stood (A521).
  final int comes;

  /// Told once it has slid out of sight.
  final VoidCallback? onHidden;

  /// Whether Back keeps it, hidden, in place of taking it off ([hidden]).
  final bool kept;

  /// What takes it off as Back leaves it: told what Back took off, as the
  /// navigator's `onDidRemovePage` is. Null on Home, which Back never leaves.
  final void Function(Page<Object?> page)? onBack;

  /// What it opens by, a part a frame ([Turns.open]; A687), sliding in
  /// meanwhile, what comes in turn fading in once it's whole ([ShowsWhole];
  /// A692). With none, all of it is there at once.
  final Opening Function()? opens;

  final Widget child;

  /// It, hidden ([hidden]): sliding out, then told [onHidden], when it
  /// [slides]; else at once.
  PhonePage hide({required bool slides, VoidCallback? onHidden}) => PhonePage(
    key: key!,
    duration: duration,
    opaque: opaque,
    hidden: true,
    slides: slides,
    comes: comes,
    onHidden: onHidden,
    kept: kept,
    onBack: onBack,
    opens: opens,
    child: child,
  );

  @override
  Route<void> createRoute(BuildContext context) => PhoneRoute(this);
}

/// A [PhonePage]'s place in the phone's stack, which its ← and the system's
/// Back go back from. Both act on the screen that shows, whatever still
/// slides out over it: one Back took off that's kept stays on top of the
/// navigator's stack until it has slid out (A131), so neither asks the
/// navigator what's on top (A563).
///
/// A finger moves it as each phone does: an iPhone's from its left edge, one
/// to one, sliding ([_EdgeSwipe]), and Android's from either, drawing it back
/// ([_DrawnBack]). Flutter's own of the two can't be used: each pops the
/// navigator's top, where a chat is kept (A131).
class PhoneRoute extends PageRoute<void> implements SwipedBack {
  PhoneRoute(PhonePage page) : super(settings: page);

  /// The phone's screen [context] is in.
  static PhoneRoute of(BuildContext context) => maybeOf(context)!;

  /// The phone's screen [context] is in; null in none, as on the desktop and
  /// in a sheet.
  static PhoneRoute? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_InScreen>()?.route;

  /// Whether [context] stands in the phone's screen that shows ([shown]), or
  /// in none, as on the desktop: what takes a key asks it as the key comes, a
  /// screen staying built under what opens over it (A660).
  static bool showsIn(BuildContext context) => maybeOf(context)?.shown ?? true;

  PhonePage get _page => settings as PhonePage;

  /// Where it is as it slides, on the one curve both ways.
  CurvedAnimation? _sliding;

  /// Whether a finger moves it ([hold]), and whether it stands where the
  /// finger has it, one to one, until it has settled from there.
  final _held = ValueNotifier(false);
  var _byFinger = false;

  /// How Android's swipe draws it back, until it has settled; null while none
  /// does. Until then the screen is one picture of itself ([_picture]).
  _DrawnBack? get _drawn => _drawnBack;
  _DrawnBack? _drawnBack;
  set _drawn(_DrawnBack? drawn) {
    final was = _drawnBack;
    _drawnBack = drawn;
    // One Back took off the stack is gone by the time it has settled.
    if (navigator == null) return;
    _picture.allowSnapshotting = drawn != null;
    if (was == null || drawn != null) return;
    _rests.value = false;
    _tellSwiped(settled: true);
  }

  /// Whether the screen is drawn as a picture of itself, by [_drawer]: at
  /// another size in each frame, a phone would make all of a chat's letters
  /// anew each time, and come late (A789).
  final _picture = SnapshotController();
  late final _drawer = _DrawnBackPainter(onPicture: _pictured);

  /// Whether what's in it rests, as its picture alone is seen: nothing in it
  /// moves or hears of what it shows changing, as what a chat does as Back
  /// leaves it, until it's live again. One that can't be a picture goes on.
  final _rests = ValueNotifier(false);

  void _pictured() {
    if (_rests.value) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_drawn != null && navigator != null) _rests.value = true;
    });
  }

  /// What moves it, or has it rest.
  late final _shifts = Listenable.merge([animation, _rests]);

  static final _fromTheRight = Tween(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );

  @override
  Duration get transitionDuration => _page.duration;

  @override
  Duration get reverseTransitionDuration => _page.duration;

  @override
  bool get opaque => _page.opaque;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Widget buildModalBarrier() => ExcludeSemantics(
    // The barrier is a separate overlay entry from the page. A kept route
    // must stop blocking the screen under it as soon as it leaves.
    excluding: _hidden,
    child: super.buildModalBarrier(),
  );

  @override
  bool get maintainState => true;

  /// What it opened by ([PhonePage.opens]); null for none.
  Opening? _opening;

  @override
  void install() {
    super.install();
    controller!.addListener(_moved);
  }

  /// Android's swipe moves it, or it settles from there.
  void _moved() {
    if (_drawn == null) return;
    _tellSwiped(settled: false);
    // One Back took off the stack goes with its last frame.
    if (!_held.value && !controller!.isAnimating) _tellSwiped(settled: true);
  }

  void _tellSwiped({required bool settled}) {
    if (subtreeContext case final at?) {
      ScreenSwiped(at, settled: settled).dispatch(at);
    }
  }

  @override
  TickerFuture didPush() {
    final slides = super.didPush();
    _opening = _page.opens?.call();
    return slides;
  }

  @override
  void didAdd() {
    super.didAdd();
    // Added with the rest of the stack, as when a window narrows to the
    // phone's width or a phone turns upright with a chat or its agent's
    // screen open, it hides what's under it from the next frame only, once
    // that is laid out as if it had shown first: a scroll view there would
    // have no extent yet to read. Until then its own ground covers what's
    // under it, and its barrier keeps that from a screen reader and the touch.
    final hiding = overlayEntries.first..opaque = false;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (isActive && animation!.isCompleted) hiding.opaque = opaque;
    });
  }

  /// Whether it is kept out of sight as its page has it ([PhonePage.hidden]).
  var _hidden = false;

  /// The last time it was opened again, as its page had it
  /// ([PhonePage.comes]).
  late var _comes = _page.comes;

  @override
  void changedInternalState() {
    super.changedInternalState();
    // Its page comes again as the motion turns on or off, which then
    // reaches its going.
    controller
      ?..duration = _page.duration
      ..reverseDuration = _page.duration;
    _hide(_page.hidden);
    if (_page.comes > _comes) {
      _comes = _page.comes;
      _startsAnew();
      _held.value = _byFinger = false;
      unawaited(controller?.forward(from: 0));
    }
  }

  /// Hides it, or shows it again, as its page has it (A131).
  void _hide(bool hidden) {
    final controller = this.controller;
    if (hidden == _hidden || controller == null) return;
    _hidden = hidden;
    if (hidden) {
      // What's under it shows as it goes, and once it has gone.
      overlayEntries.first.opaque = false;
      _held.value = false;
      if (_page.slides) {
        final onHidden = _page.onHidden;
        final goes = _byFinger && !controller.isDismissed
            ? _settle(0)
            : controller.reverse();
        goes.whenCompleteOrCancel(() {
          if (_hidden && controller.isDismissed) onHidden?.call();
        });
      } else {
        controller.value = 0;
      }
    } else {
      final drawn = _startsAnew();
      if (!_page.slides) {
        controller.value = 1;
      } else if (_byFinger) {
        unawaited(_settle(1));
      } else {
        // One you left before it was whole goes on first.
        _opening?.first();
        unawaited(controller.forward(from: drawn ? 0 : null));
      }
    }
  }

  /// Opened, it starts from its own state, never from where Android's swipe
  /// drew it back, still leaving or cut short as it left. Answers whether it
  /// was drawn back.
  bool _startsAnew() {
    if (_drawn == null) return false;
    _drawn = null;
    _byFinger = false;
    return true;
  }

  /// Takes it where it stands, at rest or still sliding in, for a finger to
  /// move ([follow]) until it lets go ([letGo]). Whose finger, and from
  /// where, is its caller's: a swipe from an iPhone's edge ([_EdgeSwipe]).
  /// One that Back took off, still sliding out over it, is gone at once, so
  /// that this one is what the stack lets go next, sliding out from the
  /// finger.
  void hold() {
    if (_over case PhoneRoute(_hidden: true, :final controller?)) {
      controller.value = 0;
    }
    final stands = _byFinger ? controller!.value : _sliding!.value;
    _held.value = _byFinger = true;
    controller!.value = stands;
  }

  /// Moves it with the finger, [by] of its width toward the end it goes out
  /// at.
  void follow(double by) {
    if (_held.value) controller!.value -= by;
  }

  /// How far out the finger has it, from 0 in its place to 1 off the screen.
  double get _out => 1 - controller!.value;

  /// The finger lets it go: it settles back in its place, unless it leaves,
  /// as what ← does takes it off from where it stands, at once or by the next
  /// frame.
  void letGo() {
    if (!_held.value) return;
    _held.value = false;
    unawaited(_settle(1));
  }

  /// Takes it from where the finger left it into its place, at 1, or out, at
  /// 0, on the one curve.
  TickerFuture _settle(double to) {
    final way = to == 0 ? controller!.animateBack : controller!.animateTo;
    if (to == 0) _drawn = _drawn?.leaving(controller!.value);
    return way(
      to,
      duration: _drawn == null ? _page.duration : Motion.full.medium,
      curve: Motion.curve,
    )..then((_) {
      _byFinger = false;
      _drawn = null;
    });
  }

  @override
  bool get takesSwipe =>
      _stands &&
      !_held.value &&
      controller!.isCompleted &&
      _page.duration > Duration.zero &&
      popDisposition == RoutePopDisposition.pop;

  /// The sheets of its own that Back closes before it leaves it, as a page's
  /// threads', the last to come the one it closes first.
  final sinks = <SwipedBack>[];

  /// What a swipe back moves while it shows: a sheet of its own, else itself;
  /// null for a step back inside it, which moves as ← moves it.
  SwipedBack? get swiped =>
      [...sinks.reversed, this].where((each) => each.takesSwipe).firstOrNull;

  @override
  void swipeTakes({required bool left}) {
    _drawn = _DrawnBack(left: left);
    hold();
  }

  @override
  void swipeFollows({required double across, required double down}) {
    if (!_held.value) return;
    _drawn = _DrawnBack(left: _drawn!.left, down: down);
    controller!.value = _DrawnBack.standsAt(across);
  }

  @override
  bool get swipeHolds => _held.value && _stands;

  @override
  void swipeStays() => letGo();

  @override
  bool didPop(void result) {
    final popped = super.didPop(result);
    _held.value = false;
    if (_byFinger && controller!.isAnimating) unawaited(_settle(0));
    return popped;
  }

  /// The ←s its screen holds, the last to come the one that shows, as one
  /// app bar crosses into another.
  final _arrows = <_ScreenArrowState>[];

  /// What stands right under it in the stack.
  Route<Object?>? _under;

  @override
  void didChangePrevious(Route<Object?>? previousRoute) {
    _under = previousRoute;
    super.didChangePrevious(previousRoute);
  }

  /// What stands right over it in the stack.
  Route<Object?>? _over;

  @override
  void didChangeNext(Route<Object?>? nextRoute) {
    _over = nextRoute;
    _hearSheet();
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<Object?> nextRoute) {
    _over = null;
    _hearSheet();
    super.didPopNext(nextRoute);
  }

  /// What the sheet over it covers of it, if one stands there ([UnderSheets]),
  /// and that sheet's own.
  final _cover = SheetCover();
  SheetCover? _sheet;

  void _hearSheet() {
    final sheet = switch (_over) {
      final CoversScreen over => over.cover,
      _ => null,
    };
    if (identical(sheet, _sheet)) return;
    _sheet?.removeListener(_underSheet);
    _sheet = sheet?..addListener(_underSheet);
    _underSheet();
  }

  void _underSheet() => _cover.tell(_sheet?.rest);

  /// Whether a sheet stands over it now, however much of it that covers: one
  /// of the app's, or one that stands in it, as a page's threads do ([sinks]).
  bool get underSheet =>
      _over is CoversScreen || sinks.any((sheet) => sheet.swipeHolds);

  /// Whether another screen has slid in over it, all of it. Read from that
  /// screen itself: `secondaryAnimation` keeps the last one's, which stood
  /// all the way in, while the one over that still slides out, as two quick
  /// Backs leave them (A563).
  bool get _covered => switch (_over) {
    final PhoneRoute over => over.animation!.isCompleted,
    _ => false,
  };

  /// Whether Back left it since the last frame, before the stack is built
  /// without it.
  var _left = false;

  /// Whether it still stands in the stack: not from when Back took it off, by
  /// the navigator or kept, though it still slides out.
  bool get _stands => isActive && !_hidden && !_left;

  /// Whether it's the screen that shows, no other over it and no sheet or
  /// question, but what still slides out: what a key goes to (A660).
  bool get shown {
    if (!_stands) return false;
    var over = _over;
    while (over is PhoneRoute && !over._stands) {
      over = over._over;
    }
    return over == null;
  }

  /// What shows where it stands: itself, or once Back left it, what's under
  /// it, however many screens leave at once, a sheet or a question open over
  /// one of them too.
  Route<Object?>? get shows => _stands
      ? this
      : switch (_under) {
          final PhoneRoute under => under.shows,
          final under => under,
        };

  /// What in it may have Back do something first, as its [ScreenFind]s.
  final _asks = <PopEntry<Object?>>[];

  @override
  void registerPopEntry(PopEntry<Object?> popEntry) {
    super.registerPopEntry(popEntry);
    _asks.add(popEntry);
  }

  @override
  void unregisterPopEntry(PopEntry<Object?> popEntry) {
    super.unregisterPopEntry(popEntry);
    _asks.remove(popEntry);
  }

  /// Goes back in it as the system's Back does: closes what's open in it, or
  /// leaves it. False on Home, where there's neither. What else is open in it
  /// goes before its Find, which the system's Back alone closes
  /// ([closesFind]), as Escape does: ← leaves with words in it, as ‹ does.
  bool back({bool closesFind = false}) {
    final open = _asks.where((each) => !each.canPopNotifier.value);
    if (open.isNotEmpty && open.every((each) => each is ScreenFind)) {
      closesFind ? (open.last as ScreenFind).closes() : leave();
      return true;
    }
    switch (popDisposition) {
      case RoutePopDisposition.bubble:
        return false;
      case RoutePopDisposition.doNotPop:
        onPopInvokedWithResult(false, null);
      case RoutePopDisposition.pop:
        leave();
    }
    return true;
  }

  /// Leaves it, whatever is open in it, for what's under it.
  void leave() {
    if (isCurrent && !_page.kept) return navigator!.pop();
    _left = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _left = false)
      ..scheduleFrame();
    _page.onBack?.call(_page);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _InScreen(
    route: this,
    child: UnderSheets(
      cover: _cover,
      child: OnTop(
        child: RowMenus(
          // A chat Back left stays built (A131), and is read no more.
          child: ThreadCover(
            covered: _page.hidden,
            child: Opens(opening: _opening, child: _page.child),
          ),
        ),
      ),
    ),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Offstage(
    // Once a screen has slid in over it, it is out of sight, as it goes on
    // there while that screen leaves it running ([PhonePage.opaque]).
    offstage: _covered,
    child: _EdgeSwipe(
      route: this,
      child: ListenableBuilder(
        listenable: _shifts,
        // Kept, once it has gone it is still and unseen, and as it goes it
        // takes no key or tap and is absent from the semantics tree.
        builder: (context, child) {
          final out = _hidden && animation.isDismissed;
          return Offstage(
            offstage: out,
            child: TickerMode(
              enabled: !out && !_rests.value,
              child: ExcludeSemantics(
                excluding: _hidden,
                child: ExcludeFocus(
                  excluding: _hidden,
                  // While a finger moves it, another taps nothing in it. Heard
                  // by itself: let go in its place, nothing else moves.
                  child: ValueListenableBuilder(
                    valueListenable: _held,
                    builder: (context, held, child) =>
                        IgnorePointer(ignoring: _hidden || held, child: child),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        child: SlideTransition(
          position: _fromTheRight.animate(_standing(animation)),
          child: _drawBack(context, animation.value, child),
        ),
      ),
    ),
  );

  /// Where it stands, from 0 off the screen to 1 in its place: on the one
  /// curve as it slides by itself, and where a finger has it.
  Animation<double> _standing(Animation<double> animation) {
    final sliding = _sliding ??= Motion.curved(animation);
    if (_drawn != null) return kAlwaysCompleteAnimation;
    return _byFinger ? animation : sliding;
  }

  /// [child], the screen, as Android's swipe draws it back while it stands
  /// [at], over what's under it, dimmed; as it is while none does.
  ///
  /// The swipe moves and shrinks it as a widget, so that what asks where a
  /// thing in it stands is told so, and [_drawer] draws the rest.
  Widget _drawBack(BuildContext context, double at, Widget child) {
    final drawn = _drawn;
    final by = drawn?.by(at) ?? 0;
    final gone = drawn?.gone(at) ?? 0;
    _drawer.draws(
      by: by,
      gone: gone,
      corners: _DrawnBack.cornersOf(context) * math.min(1, by * 1.6),
    );
    return ColoredBox(
      color: const Color(
        0xFF000000,
      ).withValues(alpha: .26 * (1 - gone) * math.min(1, by * 4 + gone)),
      child: Transform(
        alignment: Alignment.center,
        transform: drawn?.moved(by, gone) ?? Matrix4.identity(),
        child: SnapshotWidget(
          controller: _picture,
          painter: _drawer,
          // One that holds a web view or the camera can't be a picture, which
          // would have a hole in their place: it stays live.
          mode: SnapshotMode.permissive,
          autoresize: true,
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _sheet?.removeListener(_underSheet);
    _cover.dispose();
    _sliding?.dispose();
    _held.dispose();
    _rests.dispose();
    _picture.dispose();
    _drawer.dispose();
    super.dispose();
  }
}

/// A Find in one of the phone's screens, which the system's Back [closes]
/// while it's [open], before it goes back from the screen
/// ([PhoneRoute.back]; navigation.md, the system's Back is Escape; L667).
class ScreenFind extends PopEntry<void> {
  ScreenFind({required this.closes});

  /// Clears its words, and leaves its field.
  final VoidCallback closes;

  /// Whether the screen goes back past it: told at once, so that a second
  /// Back before the next frame finds it closed.
  final _shut = ValueNotifier(true);

  bool get open => !_shut.value;
  set open(bool open) => _shut.value = !open;

  @override
  ValueListenable<bool> get canPopNotifier => _shut;

  /// Nothing by itself: its screen has it close once nothing else is open.
  @override
  void onPopInvokedWithResult(bool didPop, void result) {}

  void dispose() => _shut.dispose();
}

/// How Android's swipe draws a screen back (small-r9/p1 A; design page 131),
/// as its own apps and its home screen do: smaller as the finger goes, to
/// nine tenths, leaning the way it goes, its corners rounding to the phone's
/// own; and as it leaves, from there on out, fading.
@immutable
class _DrawnBack {
  const _DrawnBack({required this.left, this.down = 0, this._leftFrom});

  /// Whether the finger came from the left edge, so that it leans right.
  final bool left;

  /// How far down the finger went from where it came down, in points.
  final double down;

  /// Where it stood as it began to leave; null until then.
  final double? _leftFrom;

  /// How far across the screen's width the finger has it as small as it goes.
  static const _whole = .46;

  /// Where a screen stands, from 1 in its place, with the finger [across] of
  /// its width: half the way out at the most, the rest its leaving's.
  static double standsAt(double across) => 1 - math.min(1, across / _whole) / 2;

  /// It, leaving from where it stands, [at].
  _DrawnBack leaving(double at) =>
      _DrawnBack(left: left, down: down, leftFrom: at);

  /// How far it's drawn back, from 0 in its place to 1 as small as the finger
  /// has it, standing [at]: the first of the finger's way the most.
  double by(double at) =>
      1 - math.pow(1 - (1 - (_leftFrom ?? at)) * 2, 3).toDouble();

  /// How far it has left, from 0 as the finger let go to 1 gone.
  double gone(double at) => switch (_leftFrom) {
    null || 0 => 0,
    final from => 1 - at / from,
  };

  /// Where it stands in its place, drawn back [by], and [gone].
  Matrix4 moved(double by, double gone) {
    final scale = 1 - .1 * by - .04 * gone;
    return Matrix4.translationValues(
      (left ? 1 : -1) * (12 * by + 90 * gone),
      down * .05 * by,
      0,
    )..scaleByDouble(scale, scale, 1, 1);
  }

  /// The corners of the phone's own screen, or as round as most phones' where
  /// it doesn't say.
  static BorderRadius cornersOf(BuildContext context) =>
      switch (MediaQuery.displayCornerRadiiOf(context)) {
        final own? => own / Zoom.factorOf(context),
        null => const BorderRadius.all(Radius.circular(Radii.screen)),
      };
}

/// Draws a screen as Android's swipe has it ([_DrawnBack]), but for where it
/// stands and its size: its corners, its shadow, and how it fades as it leaves.
/// Its picture takes them as it's drawn; one that stays live, in layers of its
/// own.
class _DrawnBackPainter extends SnapshotPainter {
  _DrawnBackPainter({required this.onPicture});

  /// Told as it draws the screen from its picture.
  final VoidCallback onPicture;

  var _by = 0.0;
  var _gone = 0.0;
  BorderRadius _corners = BorderRadius.zero;

  final _fades = LayerHandle<OpacityLayer>();
  final _rounds = LayerHandle<ClipRRectLayer>();

  static const _shadow = BoxShadow(
    color: Color(0x47000000),
    offset: Offset(0, 10),
    blurRadius: 34,
  );

  /// Draws it back [by], and [gone], its corners as round as [corners].
  void draws({
    required double by,
    required double gone,
    required BorderRadius corners,
  }) {
    if (by == _by && gone == _gone && corners == _corners) return;
    _by = by;
    _gone = gone;
    _corners = corners;
    notifyListeners();
  }

  /// [_shadow] of [shape], [seen] of it.
  void _casts(Canvas canvas, RRect shape, {double seen = 1}) =>
      canvas.drawRRect(
        shape.shift(_shadow.offset),
        _shadow.toPaint()
          ..color = _shadow.color.withValues(alpha: _shadow.color.a * seen),
      );

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    onPicture();
    final canvas = context.canvas;
    final room = offset & size;
    final shape = _corners.toRRect(room);
    final seen = 1 - _gone;
    if (_by > 0) {
      canvas.save();
      // As it fades, its shadow isn't seen through it.
      if (_gone > 0) {
        canvas.clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(room.inflate(_shadow.blurRadius * 3))
            ..addRRect(shape),
        );
      }
      _casts(canvas, shape, seen: seen);
      canvas
        ..restore()
        ..save()
        ..clipRRect(shape);
    }
    canvas.drawImageRect(
      image,
      Offset.zero & sourceSize,
      room,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, seen),
    );
    if (_by > 0) canvas.restore();
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    if (_by == 0 && _gone == 0) {
      _fades.layer = null;
      _rounds.layer = null;
      return painter(context, offset);
    }
    _fades.layer = context.pushOpacity(
      offset,
      Color.getAlphaFromOpacity(1 - _gone),
      (context, offset) {
        if (_by > 0) _casts(context.canvas, _corners.toRRect(offset & size));
        _rounds.layer = context.pushClipRRect(
          true,
          offset,
          Offset.zero & size,
          _corners.toRRect(Offset.zero & size),
          painter,
          oldLayer: _rounds.layer,
        );
      },
      oldLayer: _fades.layer,
    );
  }

  @override
  bool shouldRepaint(_DrawnBackPainter oldPainter) => oldPainter != this;

  @override
  void dispose() {
    _fades.layer = null;
    _rounds.layer = null;
    super.dispose();
  }
}

/// Says which screen of the phone's what's in it is in ([PhoneRoute.of]).
class _InScreen extends InheritedWidget {
  const _InScreen({required this.route, required super.child});

  final PhoneRoute route;

  @override
  bool updateShouldNotify(_InScreen oldWidget) => false;
}

/// A phone screen's ←, [child], whose [onBack] a swipe from an iPhone's edge
/// does too (A560). So a screen with none, as Home, has no such swipe.
class ScreenArrow extends StatefulWidget {
  const ScreenArrow({
    super.key,
    required this.onBack,
    this.stays = false,
    required this.child,
  });

  final VoidCallback onBack;

  /// Whether it goes back a step in its screen, which stays, as from a
  /// review's file to its list: then no screen follows the finger, and the
  /// step moves as ← moves it once the finger lets go.
  final bool stays;

  final Widget child;

  @override
  State<ScreenArrow> createState() => _ScreenArrowState();
}

class _ScreenArrowState extends State<ScreenArrow> {
  PhoneRoute? _screen;

  @override
  void initState() {
    super.initState();
    // None where its bar stands by itself, in none of the phone's screens.
    _screen = PhoneRoute.maybeOf(context)?.._arrows.add(this);
  }

  @override
  void dispose() {
    _screen?._arrows.remove(this);
    super.dispose();
  }

  /// Whether ← takes a tap now: not while its bar is folded away, as under a
  /// sheet that takes all the room, nor once its screen is covered or leaves.
  bool get takesTaps {
    final gate = context
        .getInheritedWidgetOfExactType<PointerGateScope>()
        ?.gate;
    return _screen!._stands &&
        TickerMode.getValuesNotifier(context).value.enabled &&
        (gate?.open ?? true);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// [child], [route]'s screen, with an iPhone's own way back over it: a swipe
/// from the screen's leading edge does what its ← does ([ScreenArrow]), the
/// screen following the finger one to one, the one under it in sight as when
/// it slides out. Let go past half, or flicked, it goes; else it comes back.
/// The strip takes the edge alone, and only a swipe into the screen: one the
/// other way, a scroll and a tap there are the screen's. Android has its own
/// Back.
///
/// Flutter's own, `CupertinoRouteTransitionMixin`'s, can't be used here: it
/// pops the navigator's top, where a chat is kept (A131), draws a transition
/// of its own, and goes nowhere from a screen whose Back closes something
/// first, which ← may leave at once.
class _EdgeSwipe extends StatefulWidget {
  const _EdgeSwipe({required this.route, required this.child});

  final PhoneRoute route;
  final Widget child;

  @override
  State<_EdgeSwipe> createState() => _EdgeSwipeState();
}

class _EdgeSwipeState extends State<_EdgeSwipe> {
  /// The ← the swipe stands in for, while it goes; and how far it has gone,
  /// in screen's widths.
  _ScreenArrowState? _arrow;
  var _across = 0.0;

  /// The ← a swipe would stand in for now, if it takes a tap: asked as the
  /// finger lands and as it starts, since its screen may leave between.
  _ScreenArrowState? get _swiped => switch (widget.route._arrows.lastOrNull) {
    final arrow? when arrow.takesTaps => arrow,
    _ => null,
  };

  void _start(DragStartDetails details) {
    final arrow = _arrow = _swiped;
    _across = 0;
    if (arrow != null && !arrow.widget.stays) widget.route.hold();
  }

  void _update(DragUpdateDetails details) {
    final by = details.primaryDelta! / context.size!.width;
    _across += by;
    widget.route.follow(by);
  }

  void _end(DragEndDetails details) {
    final arrow = _arrow;
    _arrow = null;
    if (arrow == null || !arrow.mounted) return widget.route.letGo();
    final stays = arrow.widget.stays;
    // What took the screen off meanwhile leaves nothing to go back from.
    if (!stays && !widget.route._held.value) return;
    final velocity = details.primaryVelocity ?? 0;
    final goes = velocity.abs() >= SwipeAway.flung
        ? velocity > 0
        : (stays ? _across : widget.route._out) > .5;
    if (goes) arrow.widget.onBack();
    widget.route.letGo();
  }

  void _cancel() {
    _arrow = null;
    widget.route.letGo();
  }

  @override
  Widget build(BuildContext context) => IosBackEdge(
    canStart: () => _swiped != null,
    onStart: _start,
    onUpdate: _update,
    onEnd: _end,
    onCancel: _cancel,
    child: widget.child,
  );
}
