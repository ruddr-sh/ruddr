part of 'page_pane.dart';

// The phone's sheet over the page's lower half (design page 9 v3,
// *Phone*; L55), and what it holds: the list, a note's thread, a
// question, a new note.

/// The room the page keeps above the sheet in a window shorter than a
/// desktop's, for the tap that closes it (L122).
const _aboveSheet = 48.0;

/// The most of the page's room the sheet covers at rest where the phone's
/// text is larger: the page stays in sight above it.
const _mostOfPage = .75;

/// How tall the sheet is at the most, on the phone, from the foot of the
/// page's [room] (design page 9, *Its threads*): its lower half, above which
/// a note's element is brought, or as much more of it as the phone's text is
/// larger, up to [_mostOfPage] (A497); in a window shorter than a desktop's, as on
/// a phone turned sideways, all but [_aboveSheet] of it, whatever it holds,
/// so that a page's question opens whole there; and while the [keyboard] is
/// up, all it leaves, the keyboard taking the [_aboveSheet] first as it
/// rises and giving it back as it goes, so where you write stands whole
/// over it (L122).
double _sheetHeightIn(
  BuildContext context,
  double room, {
  double keyboard = 0,
}) => inShortWindow(context)
    ? math.max(0.0, room - math.max(keyboard, _aboveSheet))
    : math.min(
        room * math.min(_mostOfPage, TextSize.times(context, FontSizes.m) / 2),
        // Over the keyboard, no more than it leaves of the page.
        math.max(room / 2, room - keyboard),
      );

/// The share of the page's [room] the sheet covers at the most
/// ([_sheetHeightIn]), from its foot: what a go to a note's place keeps it
/// above, on a page and in a Markdown file Files draws (A340).
double sheetShareIn(BuildContext context, double room) =>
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
const _heldSide = _sheetInside - onSheetSide;
const _grabRoom = 2 + 4 + SheetSizes.underGrab - sheetGap;
const sheetGap = 4.0;

/// What the page's sheet holds, at the phone's sizes (L128): a question
/// whole as it is, its ground inset at the sheet's edge; anything else
/// [_heldSide] further in, its words at [SheetSizes.side], and
/// [SheetSizes.overBar] over its foot, keyed as what it holds, so that one
/// still cross-fades into the next.
Widget? heldInSheet(Widget? held) => held == null || held is _SheetQuestion
    ? held
    : _HeldInSheet(key: held.key, child: held);

class _HeldInSheet extends StatelessWidget {
  const _HeldInSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      _heldSide,
      0,
      _heldSide,
      // The room under a box that has all of it gives way before it does
      // (L686).
      BoxHasAll.of(context) ? 0 : SheetSizes.overBar - _sheetEdge,
    ),
    child: child,
  );
}

/// A thread's head in the sheet (`.ps-nav`): its buttons' height, and the
/// room under them.
const _navHeight = 28.0;
const _navUnder = 4.0;

/// How far down the sheet its thread's first line stands, at its middle
/// (a card's `.on`), which the light line rises from.
double _sheetFirstLineIn(BuildContext context) =>
    _sheetTop +
    _grabRoom +
    sheetGap +
    TextSize.box(context, _navHeight) +
    _navUnder +
    sheetGap +
    onSheetTop +
    TextSize.line(context, FontSizes.xs, height: 1.35) / 2;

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
///
/// While you write in a window that short, over the keyboard, where the
/// room the keyboard leaves doesn't hold a box in it at its least, its
/// words and their button come first: all that stands over its foot goes
/// out of sight, its grab, and as it says in [takesAll], the page's own bar,
/// which its place puts away, as what it holds puts away what stands over
/// its foot (L122). All of it comes back as the keyboard goes, or as the
/// window's size changes, as when you turn the phone, the next layout
/// deciding again for the new one (A418).
class PageSheet extends StatefulWidget {
  const PageSheet({
    super.key,
    required this.child,
    required this.line,
    required this.onClose,
    required this.closesOnBack,
    this.takesAll,
  });

  final Widget? child;
  final Widget Function(Rect? Function() sheet, Listenable moving) line;
  final VoidCallback onClose;

  /// Whether Back closes it as it stands, in place of a step back in it, as
  /// from a thread to its list: Android's swipe back then takes it down with
  /// the finger (A587).
  final bool closesOnBack;

  /// Where it says whether it takes all the room the keyboard leaves, for
  /// its place to put away its bar meanwhile.
  final ValueNotifier<bool>? takesAll;

  @override
  State<PageSheet> createState() => _PageSheetState();
}

class _PageSheetState extends State<PageSheet>
    with TickerProviderStateMixin, GivesBoxAll
    implements SheetMoves, SwipedBack {
  /// Where it is on its rise, from the room's foot at 0 to its place at 1:
  /// on the one curve as it rises and goes back down, and with the finger
  /// as a swipe takes it.
  late final AnimationController _rise = AnimationController(vsync: this)
    ..addStatusListener((status) {
      // Down, it lets what it held go, and rests again.
      if (status.isDismissed && mounted) {
        _rests.reset();
        _filter.value = ThreadsFilter.open;
        setState(() {});
      }
    });

  /// Where it rests and where it's pulled up to, and the scroll of its
  /// list, which hands it a pull past the list's top (A96).
  late final SheetRests _rests;
  late final _scroll = SheetScroll(this);

  /// Which threads its list shows ([_InPageSheet]).
  final _filter = ValueNotifier(ThreadsFilter.open);
  late final _lineShows = ReverseAnimation(_rests.pulled);

  /// How dim the page under it is: as far as it's pulled up, and as far as
  /// it stands on its rise, so that the dim goes as it goes.
  late final Animation<double> _dims = _Times(_rests.pulled, _rise);

  @override
  void initState() {
    super.initState();
    _rests = SheetRests(vsync: this)..pulled.addListener(_pulled);
    _screen = PhoneRoute.maybeOf(context)?..sinks.add(this);
  }

  /// The phone's screen it's in, whose Back closes it first; none elsewhere.
  PhoneRoute? _screen;

  /// Whether it's pulled up, part of the way or all of it, which what it
  /// holds hears ([_InPageSheet]).
  var _pulledUp = false;

  @override
  ValueNotifier<bool>? get toldGivesAll => widget.takesAll;

  void _pulled() {
    final up = _rests.pulled.value > 0;
    if (up != _pulledUp && mounted) setState(() => _pulledUp = up);
  }

  late final Animation<Offset> _slide = _rise.drive(
    Tween(begin: const Offset(0, 1), end: Offset.zero),
  );

  /// Where and when a touch went down on the page above it ([_onPage]).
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
    _screen?.sinks.remove(this);
    _scroll.dispose();
    _filter.dispose();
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
  bool get takesSwipe =>
      widget.child != null &&
      widget.closesOnBack &&
      _rise.isCompleted &&
      Motion.of(context).medium > Duration.zero;

  @override
  void swipeTakes({required bool left}) {}

  @override
  void swipeFollows({required double across, required double down}) {
    if (widget.child == null) return;
    SheetSwipe.sinks(_rise, _panel.currentContext, across);
  }

  @override
  bool get swipeHolds => widget.child != null;

  @override
  void swipeStays() {
    if (widget.child != null) _up();
  }

  @override
  bool get moving => widget.child == null || _rise.value < 1 || _rests.between;

  @override
  bool get rises =>
      widget.child != null && _rise.value >= 1 && _rests.rises(_height ?? 0);

  @override
  double get pulled => _rests.pulled.value;

  /// Hears each touch that reaches the page above the sheet, which gets it
  /// too: over the page and under the sheet, across the sheet's room. A touch
  /// on whatever stands over the page then, as what the sheet opened, the list
  /// of a box in it, a menu, a dialog or a picture whole, never comes this
  /// far, so that none of them closes the sheet (A577).
  late final Widget _onPage = Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) => _downAbove = event,
    onPointerUp: _upAbove,
    onPointerCancel: (_) => _downAbove = null,
  );

  /// A touch that went down on the page above lifted: a tap, lifting soon
  /// and near where it went down, closes the sheet, and a scroll or a long
  /// press leaves it.
  void _upAbove(PointerUpEvent event) {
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
        // A box in what it holds short of room, while you write over the
        // keyboard, has it take all of it.
        final holds = BoxHasAll(
          all: givesAll,
          child: BoxRoomsShort(
            onShort: boxShort,
            child: SheetPulls(
              sheet: this,
              child: _InPageSheet(
                scroll: _scroll,
                filter: _filter,
                child: _SheetRoom(
                  tallest: _pulledUp
                      ? _rests.full - bar
                      : _sheetHeightIn(
                          context,
                          room.maxHeight,
                          keyboard: keyboard,
                        ),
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
              ),
            ),
          ),
        );
        // What stands in it goes by its ground (L744).
        final content = StandingOn(
          raised: true,
          child: ScrolledInSheet(child: holds),
        );
        final beside = Sizes.of(context).besideSheet(
          room.maxWidth,
          ratio: MediaQuery.devicePixelRatioOf(context),
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            // A tap on the page above it closes it.
            Positioned.fill(child: _onPage),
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
              left: beside,
              right: beside,
              bottom: keyboard - bar,
              // Below the screen's foot, it doesn't show, the keyboard over
              // its ground while up.
              child: ClipRect(
                clipper: _AboveFoot(keyboard),
                child: SlideTransition(
                  position: _slide,
                  child: LaidOut(
                    onLaidOut: (_) => _laidOut.value++,
                    child: ListenableBuilder(
                      listenable: _rests.pulled,
                      builder: (context, _) {
                        // On its way up, and up, as tall as it's been pulled,
                        // what it holds taking all of that.
                        final pulled = _rests.pulled.value > 0;
                        // Its ground runs on under the keyboard to the
                        // screen's foot, as under the system's bar, so that
                        // the keyboard, falling ahead of the frames that
                        // follow it, uncovers the sheet's own ground (A178).
                        return Stack(
                          fit: StackFit.passthrough,
                          clipBehavior: Clip.none,
                          children: [
                            ConstrainedBox(
                              key: _panel,
                              constraints: pulled
                                  ? BoxConstraints.tightFor(
                                      height: _rests.height,
                                    )
                                  : BoxConstraints(maxHeight: rest),
                              child: BoxPlace(
                                // The sheet at its most, over the keyboard,
                                // is its threads' boxes' place, as the
                                // margin is on the desktop (polish.md, *4*).
                                child: Semantics(
                                  container: true,
                                  explicitChildNodes: true,
                                  label: "The page's sheet",
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: palette.surface,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(Radii.sheet),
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
                                      onVerticalDragEnd: (details) => let(
                                        details.velocity.pixelsPerSecond.dy,
                                      ),
                                      child: Padding(
                                        padding: _sheetInsets.copyWith(
                                          top: givesAll ? 0 : null,
                                          bottom: givesAll
                                              ? SheetPanel.tightFoot
                                              : _sheetInsets.bottom + bar,
                                        ),
                                        // Pulled up, what it holds takes the
                                        // sheet's height with the finger. In
                                        // less room than its grab, that goes
                                        // out of sight.
                                        child: GiveWay(
                                          fills: pulled,
                                          foot: const SizedBox.shrink(),
                                          // Out of sight while it
                                          // takes all the room.
                                          top: Fold(
                                            child: givesAll
                                                ? null
                                                : const Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .stretch,
                                                    children: [
                                                      _grab,
                                                      SizedBox(
                                                        height: sheetGap,
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                          // Reduced motion takes its height at once:
                                          // an AnimatedSize given no time lays itself
                                          // out again as it lays out.
                                          body: motion.medium == Duration.zero
                                              ? content
                                              : AnimatedSize(
                                                  duration: motion.medium,
                                                  curve: Motion.curve,
                                                  alignment:
                                                      Alignment.topCenter,
                                                  child: content,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (keyboard > 0)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: -keyboard,
                                height: keyboard,
                                child: ColoredBox(color: palette.surface),
                              ),
                          ],
                        );
                      },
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

/// What a code under the sheet draws as its [PageSheet.line]: nothing, as
/// it has no light line, telling [onTop] where the sheet's top stands on
/// the screen as it moves, for the code to keep the lines you write on in
/// sight above it ([ReviewPhoneCode.sheetTop]; L617); none once it's gone.
class SheetTop extends StatefulWidget {
  const SheetTop({
    super.key,
    required this.sheet,
    required this.moving,
    required this.onTop,
  });

  final Rect? Function() sheet;
  final Listenable moving;
  final ValueChanged<double?> onTop;

  @override
  State<SheetTop> createState() => _SheetTopState();
}

class _SheetTopState extends State<SheetTop> {
  var _asked = false;

  @override
  void initState() {
    super.initState();
    widget.moving.addListener(_moved);
    _moved();
  }

  /// Built again with the sheet's room, as the keyboard comes up under the
  /// sheet, which moves it and lays nothing of it out.
  @override
  void didUpdateWidget(SheetTop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moving != widget.moving) {
      oldWidget.moving.removeListener(_moved);
      widget.moving.addListener(_moved);
    }
    _moved();
  }

  @override
  void dispose() {
    widget.moving.removeListener(_moved);
    final onTop = widget.onTop;
    WidgetsBinding.instance.addPostFrameCallback((_) => onTop(null));
    super.dispose();
  }

  /// It moved, or was laid out: where it stands is read once this frame is.
  void _moved() {
    if (_asked) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      if (!mounted) return;
      final room = context.findRenderObject();
      final sheet = widget.sheet();
      if (sheet == null || room is! RenderBox) return;
      widget.onTop(room.localToGlobal(sheet.topLeft).dy);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// What the page's sheet on the phone tells what it holds: the scroll of
/// its list, which hands the sheet a pull past the list's top (A96), and
/// which threads the list shows, kept as you go into one and back, Open
/// each time the sheet comes up (A500).
class _InPageSheet extends InheritedWidget {
  const _InPageSheet({
    required this.scroll,
    required this.filter,
    required super.child,
  });

  final SheetScroll scroll;
  final ValueNotifier<ThreadsFilter> filter;

  static SheetScroll? scrollOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InPageSheet>()?.scroll;

  static ValueNotifier<ThreadsFilter>? filterOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_InPageSheet>()?.filter;

  @override
  bool updateShouldNotify(_InPageSheet oldWidget) =>
      scroll != oldWidget.scroll || filter != oldWidget.filter;
}

/// How tall the page's sheet on the phone is at the most for what it
/// holds, which a question whole takes ([_TallestInSheet]): its share of
/// the room at rest, as the keyboard leaves it, and pulled up, the room
/// under the app bar (A96). Apart from [_InPageSheet], so that a step of
/// the keyboard or a pull tells the one widget that takes it, and builds
/// nothing else (A178).
class _SheetRoom extends InheritedWidget {
  const _SheetRoom({required this.tallest, required super.child});

  final double tallest;

  /// How tall [context]'s sheet lets what it holds stand; endless under none.
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SheetRoom>()?.tallest ??
      double.infinity;

  @override
  bool updateShouldNotify(_SheetRoom oldWidget) => tallest != oldWidget.tallest;
}

/// [child] as tall as the page's sheet is at the most ([_SheetRoom]), and
/// as tall as it is under none.
class _TallestInSheet extends StatelessWidget {
  const _TallestInSheet({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: _SheetRoom.of(context)),
    child: child,
  );
}

/// [first] times [next], as each moves.
class _Times extends CompoundAnimation<double> {
  _Times(Animation<double> first, Animation<double> next)
    : super(first: first, next: next);

  @override
  double get value => first.value * next.value;
}

/// Clips what stands below its foot, and the [keyboard] under it, and
/// nothing above or beside it, where a raised sheet's shadow falls.
class _AboveFoot extends CustomClipper<Rect> {
  const _AboveFoot(this.keyboard);

  /// How far under its foot the keyboard runs, to the screen's foot: its
  /// ground's room under the keyboard.
  final double keyboard;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -size.width,
    -size.height,
    2 * size.width,
    size.height + keyboard,
  );

  @override
  bool shouldReclip(_AboveFoot oldClipper) => keyboard != oldClipper.keyboard;
}

/// The sheet's grab (page 9's `.grab`), in its room: 2 px above it, and the
/// rest of [_grabRoom] under it.
const _grab = SheetGrab(margin: EdgeInsets.only(top: 2, bottom: _grabRoom - 6));

/// A thread whole on the phone's sheet, whatever it stands on, a page, a
/// review's code or a file (design page 9, *A thread*; A534): its head,
/// ‹ Threads, which it is of the [open] ones, [thread] among them, with ‹
/// and › to those around it, or how it was [resolved] ([SheetNav]); then
/// its [card], as a margin holds it but with no box of its own, its field
/// the one box (decisions.md, *A note is its thread*), none until it's read.
class ThreadOnSheet<K> extends StatelessWidget {
  const ThreadOnSheet({
    super.key,
    required this.open,
    required this.thread,
    required this.resolved,
    required this.onThread,
    required this.onBack,
    required this.card,
  });

  /// The open threads it stands among, in their list's order.
  final List<K> open;

  /// Which it is; null until it's read.
  final K? thread;

  /// What says how it was resolved, in one line, as `Resolved in v2`; null
  /// while it's open.
  final Widget? resolved;

  /// Shows another of the [open] ones.
  final ValueChanged<K> onThread;

  /// What ‹ Threads does.
  final VoidCallback onBack;

  final Widget? card;

  @override
  Widget build(BuildContext context) {
    final at = open.indexWhere((each) => each == thread);
    return GiveWay(
      fills: false,
      // Out of sight while its box takes all the room (phone.md; A418).
      top: Fold(
        cutsOpen: false,
        child: BoxHasAll.of(context)
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: sheetGap),
                child: SheetNav(
                  onBack: onBack,
                  at: at < 0 ? null : (at, open.length),
                  resolved: resolved,
                  onStep: (by) => onThread(open[(at + by) % open.length]),
                ),
              ),
      ),
      body: card ?? const SizedBox.shrink(),
      foot: const SizedBox.shrink(),
    );
  }
}

/// A page's thread on the phone's sheet ([ThreadOnSheet]): your note [note],
/// or [github], GitHub's on a PR's lines (A197), its card with no box, or, in a
/// PR's review, its two, one under the other ([ReviewThreadCards]). Showing, its
/// replies are read, while the pane is on show ([OnShow]). You're in it for as
/// long as it stands there ([_useLeaves]).
class SheetThread extends HookConsumerWidget {
  const SheetThread({
    super.key,
    required this.page,
    required this.note,
    this.github,
    required this.onShowVersion,
    this.onBack,
  });

  final PageId page;
  final String note;
  final ReviewThread? github;

  final VoidCallback onShowVersion;

  /// What ‹ Threads does: back to the sheet's list for none.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panel = PageShowingScope.of(context, ref);
    final notes = ref.watch(pageViewProvider(page)).value?.notes;
    final found = notes?.where((each) => each.id == note).firstOrNull;
    final thread =
        github ?? (found == null ? null : ReviewThread.ofNote(found));
    _useLeaves(ref, page, thread);
    return ThreadOnSheet<String>(
      open: openThreadsOf(ref, page),
      thread: thread?.key,
      resolved: switch (thread) {
        null => null,
        _ when reviewThreadOpen(thread) => null,
        ReviewThread(:final note?) when !note.open => ResolvedBy.ofNote(
          note,
          chat: ref.watch(agentPageProvider(page).select((row) => row?.chat)),
        ),
        _ => const Text(resolvedLabel),
      },
      onThread: (key) => panel.showOnPage(PageNoteShows(key)),
      onBack: onBack ?? () => panel.showOnPage(const PageList()),
      card: switch (thread) {
        null => null,
        _
            when ReviewThreadCards.standsSo(
              thread,
              ofPull: () => _ofPull(ref, page),
            ) =>
          ReviewThreadCards(page: page, thread: thread, boxed: false),
        ReviewThread(:final note?) => NoteCard(
          page: page,
          note: note,
          look: ThreadCardLook.whole,
          focused: true,
          boxed: false,
          onFocus: () {},
          onShowVersion: onShowVersion,
        ),
        _ => null,
      },
    );
  }
}

/// As the sheet lets [page]'s [thread] go, you leave it: what stood whole in
/// it is held no more ([heldWholeProvider]), a card you opened and left empty is
/// gone ([CardsOpened.leaves]), and none of GitHub's comments in it is new to you
/// ([GitHubNews.leaves]; A763).
void _useLeaves(WidgetRef ref, PageId page, ReviewThread? thread) {
  final key = thread?.key;
  final github = thread?.github?.id;
  // Each thread's own, as what lets one go runs once the next has built.
  final drawn = useMemoized(() => ObjectRef<ReviewThread?>(null), [page, key])
    ..value = thread;
  useEffect(() {
    if (key == null) return null;
    final holds = ref.read(heldWholeProvider);
    final opened = ref.read(cardsOpenedProvider(page).notifier);
    return () {
      final left = drawn.value!;
      for (final card in [
        if (left.note case final note?) noteThread(page, note.id),
        gitHubCardOf(page, left),
        talkCardOf(page, left),
      ]) {
        holds.remove(card);
      }
      // Once the frame it goes in has built, which nothing may change.
      scheduleMicrotask(() => opened.leaves(left));
    };
  }, [page, key]);
  useEffect(() {
    if (github == null) return null;
    final news = ref.read(gitHubNewsProvider(page).notifier);
    return () {
      final left = drawn.value?.github;
      if (left != null) scheduleMicrotask(() => news.leaves(left));
    };
  }, [page, key, github]);
}

/// A page's question whole in the sheet, on the phone (A78; navigation.md,
/// *The phone*): its head, ‹ Threads back to the sheet's list, and which it
/// is of the page's open questions in page order, with ‹ and ›; then the
/// question as the margin holds it, the decision's header without its ‹,
/// as tall as the sheet is at the most ([_TallestInSheet]), as it
/// cross-fades out too. In less room than its head, the decision's and its
/// box take, the decision's body gives way first, and then its head goes
/// out of sight above (L122). Its heads stand on the sheet's grey, and the
/// rest on the decision's own ground, inset with a small grey margin round
/// it (phone/p2 B; L128).
class _SheetQuestion extends ConsumerWidget {
  const _SheetQuestion({super.key, required this.page, required this.id});

  final PageId page;
  final DecisionId id;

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
    return _TallestInSheet(
      child: _PageQuestion(
        page: page,
        id: id,
        // On the sheet's grey, the decision's own ground inset under its
        // head (phone/p2 B; L128).
        inset: true,
        above: Fold(
          cutsOpen: false,
          child: BoxHasAll.of(context)
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _heldSide,
                    0,
                    _heldSide,
                    sheetGap,
                  ),
                  child: SheetNav(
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
      ),
    );
  }
}

/// A thread's head in the sheet (page 9's `.ps-nav`), or a question's
/// (A78): ‹ Threads, back to the list; and, for an open one, which it is of
/// the open ones of its [kind] in page order, as `1 of 3`, with ‹ and › to
/// the one before and the one after, round from the last to the first; for
/// a resolved thread, in their place, what resolved it.
class SheetNav extends StatelessWidget {
  const SheetNav({
    super.key,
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

  /// What says how it was resolved, in one line, as `Resolved in v2`; null
  /// while it is open.
  final Widget? resolved;

  /// Steps by one, back or on.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, _navHeight);
    final small = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, _navUnder),
      child: SizedBox(
        height: tall,
        child: Row(
          spacing: 10,
          children: [
            BackToThreads(onTap: onBack),
            Expanded(
              child: switch (resolved) {
                final resolved? when at == null => Align(
                  alignment: Alignment.centerRight,
                  child: DefaultTextStyle.merge(
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                    child: WholeLine(child: resolved),
                  ),
                ),
                _ => const SizedBox.shrink(),
              },
            ),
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
    return Tip(
      tip: label,
      onPhone: true,
      excludeFromSemantics: true,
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
                      borderRadius: BorderRadius.circular(
                        Radii.control(small ? 24 : _navHeight),
                      ),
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
    // The file its versions open with, as the page's view has it.
    final file = ref.watch(
      pageViewProvider(page).select((view) => view.value?.file),
    );
    final changes = version > 1 && file != null
        ? ref
              .watch(pageChangesProvider((page, version - 1, version, file)))
              .value
        : null;
    final parts = [
      if (changes != null && changes.count > 0)
        countLabel(changes.count, 'change'),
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
    final hours = Hours.of(context);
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
        when: stampLabel(at, now, hours),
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
///
/// In your talk's card in GitHub's thread, [github] (A197; review.md, *A GitHub
/// thread*), your first words begin your [note] in it, the box keeping its words
/// by the thread's key until they do. Where its thread can hold a draft for
/// GitHub, GitHub's or one on your note's lines, Draft comment stands under it
/// ([DraftCommentChip]), Draft again once a draft stands, [drafted]: the words in
/// the box go with it, asking the agent for your words on GitHub.
///
/// The one [onGitHub], at GitHub's card's foot (thread-apart/p1 A), makes its
/// words your reply there, into your review ([Backend.commentOnGitHub]), or your
/// comment on your note's lines, the thread's one draft: [under] one that stands,
/// a blank line between (A620).
///
/// It's the one composer, its card's (review.md, *Round 6*'s *A note's
/// card*): at rest one row, saying in a review whom its words are for, and
/// Reply… on a page; once you're in it, its foot opens under its words
/// ([CardFoot]), with the clip, the suggestion where its lines on the new
/// side take one ([SuggestedLines]), and its buttons: Draft comment where
/// it drafts, then Add note, or, for GitHub, Start a review, Add review
/// comment once a review waits. No words stand under it. Preview on its
/// card's head shows its words as the thread will draw them ([BoxPreview]).
class _NoteField extends ConsumerWidget {
  const _NoteField({
    super.key,
    required this.page,
    required this.box,
    required this.note,
    required this.reopens,
    this.github,
    this.drafts = false,
    this.outside = false,
    this.drafted = false,
  }) : onGitHub = false,
       replies = false,
       under = null;

  const _NoteField.onGitHub({
    super.key,
    required this.page,
    required this.box,
    required this.note,
    required this.github,
    required this.replies,
    required this.under,
  }) : onGitHub = true,
       reopens = false,
       drafts = false,
       outside = false,
       drafted = false;

  final PageId page;

  /// The key its words are kept by: its thread's, [noteBoxOf], [threadBoxOf] or
  /// [gitHubBoxOf], one for each card of a thread wherever it stands.
  final KeptBox box;

  /// Its note, as `n3`; none for GitHub's thread with no words of yours in
  /// it yet.
  final String? note;

  /// Whether your words open its thread again: your note's once resolved, and
  /// GitHub's once you resolved it here. One resolved on GitHub stays so.
  final bool reopens;

  /// GitHub's thread it's in, by its first comment's id.
  final int? github;

  /// Whether its thread holds a draft for GitHub, where Draft comment
  /// stands in its foot; faded, where GitHub's diff shows none of its lines,
  /// [outside] (A723).
  final bool drafts;
  final bool outside;

  /// Whether a draft for GitHub stands in its thread: not before it's asked
  /// for, nor once it went.
  final bool drafted;

  /// Whether its words are for GitHub: a reply to what's there, which it
  /// [replies] to, or a comment; and the draft they go under, as you see it,
  /// none for the first.
  final bool onGitHub;
  final bool replies;
  final PageEntry? under;

  /// What the one for GitHub says, empty.
  static const replyHint = 'Reply on GitHub';
  static const commentHint = DraftInPlace.hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final github = this.github;
    final note = this.note;
    final key = box;
    final ask = ref.watch(threadBoxesProvider.select((all) => all[key]));
    // The lines GitHub's thread is on, as a note in it says them.
    String linesOf(int thread) =>
        ref
            .read(reviewProvider(page))
            .value
            ?.github
            ?.threadOf(thread)
            ?.notePath ??
        '';
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final previewing = ref.watch(
      boxPreviewsProvider.select((all) => all.contains(key)),
    );
    // A review waits once anything does for Post review (S516).
    final waits = onGitHub && reviewWaits(ref, page);
    final suggested = SuggestedLines.of(context)?.text;
    // A review thread's box is the one composer, its card's; a page's
    // elsewhere keeps its Send (review.md, *Round 6*'s *A note's card*).
    final composes = ref.watch(
      agentPageProvider(page).select((row) => row?.review ?? false),
    );
    Future<void> send(
      String words,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final kept = trimmedWithChips(words, chips);
      // Read before the send: you may leave the thread while it goes, its
      // box gone before the server answers.
      final goings = ref.read(goingProvider.notifier);
      final acts = ref.read(actsProvider.notifier);
      final previews = ref.read(boxPreviewsProvider.notifier);
      // GitHub takes a reply's words alone: what you attached comes back to
      // the box with them.
      if (onGitHub && images.isNotEmpty) {
        throw const Refused(wordsAloneOnGitHub);
      }
      if (onGitHub && github != null) {
        final path = linesOf(github);
        await _draftsForGitHub(
          ref,
          key,
          ToGitHubThread(page, github, OnGitHub.comment, path: path),
          thread: (id: github, path: path),
          words: kept.text,
        );
      } else if (onGitHub) {
        // On your note's lines, as that note's draft, under one that stands
        // there as the server takes it.
        await _draftsForGitHub(
          ref,
          key,
          ToPageNote(page, note!, PageWords.comment, under: under?.words),
          note: note,
          joins: true,
          words: kept.text,
        );
      } else {
        // On its way in its thread until the server takes it or refuses
        // it, an answer lost on the way sent again under its id (A338),
        // an act of yours that opens the note again from the frame you
        // send it, as the server will ([writingIn]; A425).
        await acts.act(
          [if (note != null) writingIn(page, note)],
          what: note,
          () => goings.send(
            key,
            note == null && github != null
                ? ToGitHubThread(
                    page,
                    github,
                    OnGitHub.note,
                    path: linesOf(github),
                  )
                : ToPageNote(page, note ?? '', PageWords.reply, gitHub: github),
            from: key,
            landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
            words: kept.text,
            images: images,
            chips: kept.chips,
          ),
        );
      }
      previews.done(key);
    }

    // Draft comment: your words, which may be none, as Send gives them,
    // asking its agent for yours on GitHub. On its way in the one sender,
    // as Send's words are, which goes again with nothing of this card's:
    // you may have left the review by then (A338).
    Future<void> askDraft(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    ) async {
      final kept = trimmedWithChips(text, chips);
      await ref
          .read(goingProvider.notifier)
          .send(
            draftCommentGoing(key),
            note == null && github != null
                ? ToGitHubThread(
                    page,
                    github,
                    OnGitHub.askDraft,
                    path: linesOf(github),
                  )
                : ToPageNote(
                    page,
                    note ?? '',
                    PageWords.askDraft,
                    gitHub: github,
                  ),
            from: key,
            words: kept.text,
            images: images,
            chips: kept.chips,
            landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
          );
    }

    final project = ref.watch(
      agentPageProvider(page).select((row) => row?.project),
    );
    return WordsForGitHub(
      project: onGitHub ? project : null,
      repository: !onGitHub
          ? null
          : ref.watch(
              reviewShownProvider(
                page,
              ).select((review) => review.value?.repository),
            ),
      child: MessageBox(
        draft: key,
        look: BoxLook.card.carriedIn(
          context,
          foot: composes ? DraftInPlace.footHeight : 0,
        ),
        send: composes ? BoxSend.none : BoxSend.whileWritten,
        growsUp: false,
        noImages: onGitHub ? noImagesOnGitHub : null,
        typeIn: ask,
        hint: switch (onGitHub) {
          true => replies ? replyHint : commentHint,
          _ when reopens => 'Write to reopen it',
          // In a review, whose threads GitHub's stand among, it says whom
          // its words are for (L729).
          _ when github != null || composes =>
            'Write a note for ${agent ?? 'its agent'}',
          _ => 'Reply…',
        },
        onSend: send,
        preview: composes && previewing ? BoxPreview(box: key) : null,
        foot: !composes
            ? null
            : (tools) => CardFoot(
                tools: tools,
                // GitHub takes a comment's words alone (S516).
                pictures: !onGitHub,
                suggestion: switch (suggested) {
                  final lines? => suggestionOf(lines),
                  null => null,
                },
                buttons: [
                  if (drafts)
                    DraftCommentChip(
                      drafted: drafted,
                      outside: outside,
                      onAsk: () => tools.send(askDraft, blank: true),
                    ),
                  Button(
                    label: onGitHub
                        ? (waits ? CardFoot.addLabel : CardFoot.startLabel)
                        : CardFoot.addNoteLabel,
                    look: ButtonLook.ink,
                    small: true,
                    onPressed: tools.written ? () => tools.send(send) : null,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Whether PR review [page] waits for Post review, a draft of anything in
/// it (S516; [ReviewToPost.waits]): where Start a review says Add review
/// comment.
bool reviewWaits(WidgetRef ref, PageId page) {
  final review = ref.watch(reviewShownProvider(page).select((r) => r.value));
  if (review == null) return false;
  final thread = ref.watch(
    pageViewProvider(page).select((view) => view.value?.thread),
  );
  return ReviewToPost.of(review, thread ?? const []).waits;
}

/// What the box a reply to [page]'s note [note] is written in is known
/// by, which keeps it until it goes.
KeptBox replyDraft(PageId page, String note) =>
    PlaceBox(DraftPlace.page(page, 'reply:$note'));

/// What Draft comment's words on their way from the box [box] are known by
/// in the one sender (A338): apart from what Send's are, as no thread draws
/// them on their way, a draft asked for with no words of yours drawn as
/// "You asked for a draft" once the server holds it.
Object draftCommentGoing(Object box) => ('draft comment going', box);

/// What a new note's words on their way from [page]'s box are known by
/// (A338): its card's, as it opened [on] what it notes, a click on the
/// page or a review's box on its lines, so that a card opened since, on
/// the same place or another, draws none of them.
Object newNoteGoing(PageId page, Object on) => ('new note going', page, on);

/// A page's question beside the drawing (the decisions page's next version
/// state): the decision, with Back to the page's list, its replies seen
/// while it shows, the pane on show ([DecisionSeen]), as in the panel; in
/// the sheet, [above] its head.
class _PageQuestion extends HookConsumerWidget {
  const _PageQuestion({
    required this.page,
    required this.id,
    this.above,
    this.inset = false,
  });

  final PageId page;
  final DecisionId id;

  /// What stands above the decision's head: the sheet's head.
  final Widget? above;

  /// Whether it stands inset on the sheet ([DecisionPane.inset]).
  final bool inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    return DecisionSeen(
      decision: id,
      child: DecisionPane(
        id: id,
        onPage: true,
        pageStandsAt: reading.at,
        above: above,
        inset: inset,
        threadFrom: note == null
            ? null
            : _FromNote(note: note, name: reading.nameOf(note.address)),
      ),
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
                  'From your note on ${noteTitleOf(note.text, note.path, note.quoted)}',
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
