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
}) => _inShortWindow(context)
    ? math.max(0.0, room - math.max(keyboard, _aboveSheet))
    : math.min(
        room * math.min(_mostOfPage, TextSize.times(context, FontSizes.m) / 2),
        // Over the keyboard, no more than it leaves of the page.
        math.max(room / 2, room - keyboard),
      );

/// Whether the window is shorter than a desktop's, as a phone turned
/// sideways is ([_sheetHeightIn]).
bool _inShortWindow(BuildContext context) =>
    MediaQuery.sizeOf(context).height * Zoom.factorOf(context) <
    FormFactor.desktopFromHeight;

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
    this.takesAll,
  });

  final Widget? child;
  final Widget Function(Rect? Function() sheet, Listenable moving) line;
  final VoidCallback onClose;

  /// Where it says whether it takes all the room the keyboard leaves, for
  /// its place to put away its bar meanwhile.
  final ValueNotifier<bool>? takesAll;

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
  }

  /// Whether it's pulled up, part of the way or all of it, which what it
  /// holds hears ([_InPageSheet]).
  var _pulledUp = false;

  /// Whether it takes all the room the keyboard leaves, all that stands
  /// over its foot out of sight ([PageSheet]): from when a box in it was
  /// short of room while the keyboard was up, until the keyboard goes or
  /// the window's size changes from [_takenIn], whatever the room it then
  /// gives the box.
  var _takesAll = false;

  /// The window's size when it took all the room, which what it put out
  /// of sight holds for.
  Size? _takenIn;

  /// A box in it is [short] of room, or no longer is ([BoxRoomsShort]).
  void _boxShort(bool short) {
    if (!short || _takesAll || !mounted) return;
    if (MediaQuery.viewInsetsOf(context).bottom <= 0) return;
    if (!_inShortWindow(context)) return;
    _takenIn = MediaQuery.sizeOf(context);
    _say(takesAll: true);
  }

  void _say({required bool takesAll}) {
    setState(() => _takesAll = takesAll);
    widget.takesAll?.value = takesAll;
  }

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
    // Back as it was once the keyboard goes, or once the window's size
    // changes, its place told once this frame is built; the next layout
    // decides again for the window it's in.
    if (_takesAll &&
        (MediaQuery.viewInsetsOf(context).bottom <= 0 ||
            MediaQuery.sizeOf(context) != _takenIn)) {
      _takesAll = false;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_takesAll) widget.takesAll?.value = false;
      });
    }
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
  bool get moving => widget.child == null || _rise.value < 1 || _rests.between;

  @override
  bool get rises =>
      widget.child != null && _rise.value >= 1 && _rests.rises(_height ?? 0);

  @override
  double get pulled => _rests.pulled.value;

  /// A touch went down outside the sheet: on the page above it, when it is
  /// in the sheet's room, and not on the page's bar.
  void _downOutside(PointerDownEvent event) {
    final room = context.findRenderObject();
    // One on a picture its box opened whole, over the page, is none
    // (A343).
    final above =
        !imageShowsWhole &&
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
        // A box in what it holds short of room, while you write over the
        // keyboard, has it take all of it.
        final content = BoxRoomsShort(
          onShort: _boxShort,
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
              // Below the screen's foot, it doesn't show, the keyboard over
              // its ground while up. A tap outside it, on the page above,
              // closes it.
              child: TapRegion(
                onTapOutside: _downOutside,
                onTapUpOutside: _upOutside,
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
                                        borderRadius:
                                            const BorderRadius.vertical(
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
                                            bottom: _sheetInsets.bottom + bar,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              // Out of sight while it
                                              // takes all the room.
                                              Fold(
                                                child: _takesAll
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
                                              Flexible(
                                                // Pulled up, what it holds takes the
                                                // sheet's height with the finger.
                                                fit: pulled
                                                    ? FlexFit.tight
                                                    : FlexFit.loose,
                                                // Reduced motion takes its height at once:
                                                // an AnimatedSize given no time lays itself
                                                // out again as it lays out.
                                                child:
                                                    motion.medium ==
                                                        Duration.zero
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
    constraints: BoxConstraints(
      maxHeight:
          context.dependOnInheritedWidgetOfExactType<_SheetRoom>()?.tallest ??
          double.infinity,
    ),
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

  /// What resolved it, as `Resolved in v2`; null while it's open.
  final String? resolved;

  /// Shows another of the [open] ones.
  final ValueChanged<K> onThread;

  /// What ‹ Threads does.
  final VoidCallback onBack;

  final Widget? card;

  @override
  Widget build(BuildContext context) {
    final at = open.indexWhere((each) => each == thread);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetNav(
          onBack: onBack,
          at: at < 0 ? null : (at, open.length),
          resolved: resolved,
          onStep: (by) => onThread(open[(at + by) % open.length]),
        ),
        const SizedBox(height: sheetGap),
        if (card case final card?) Flexible(child: card),
      ],
    );
  }
}

/// A page's thread on the phone's sheet ([ThreadOnSheet]): your note [note],
/// or [github], GitHub's on a PR's lines (A197), each its one card, with no
/// box. Showing, its replies are read, while the pane is on show ([OnShow]).
class SheetThread extends ConsumerWidget {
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
    return ThreadOnSheet<String>(
      open: openThreadsOf(ref, page),
      thread: thread?.key,
      resolved: switch (thread) {
        null => null,
        _ when reviewThreadOpen(thread) => null,
        ReviewThread(github: null, note: PageNote(resolvedIn: final version?))
            when version > 0 =>
          'Resolved in v$version',
        _ => 'Resolved',
      },
      onThread: (key) => panel.showOnPage(PageNoteShows(key)),
      onBack: onBack ?? () => panel.showOnPage(const PageList()),
      card: switch (thread) {
        null => null,
        ReviewThread(github: null, :final note?) => NoteCard(
          page: page,
          note: note,
          look: ThreadCardLook.whole,
          focused: true,
          boxed: false,
          onFocus: () {},
          onShowVersion: onShowVersion,
        ),
        _ => GitHubThreadCard(page: page, thread: thread, boxed: false),
      },
    );
  }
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
        above: Padding(
          padding: const EdgeInsets.fromLTRB(_heldSide, 0, _heldSide, sheetGap),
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

  /// What resolved it, as `Resolved in v2`; null while it is open.
  final String? resolved;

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
    return Tip(
      tip: label,
      onPhone: true,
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
///
/// In GitHub's thread of a PR's review, [github] (A197; review.md, *A
/// GitHub thread*), your first words begin your [note] in it, the box
/// keeping its words by the thread's key until they do. Where its thread
/// holds a draft for GitHub, GitHub's or one on your note's lines, Draft
/// comment stands under it ([DraftCommentChip]), Drafted once a draft
/// stands, [draft]: the words in the box go with it, asking the agent
/// for your words on GitHub. Once Edit put a draft's words in it, its Send
/// keeps them as your edit of the draft, until they go or you empty it
/// ([threadBoxesProvider]). In GitHub's thread, Note and Comment on its
/// card's head say where its words go (gh-reply/p1 A; review-r6/p3 A):
/// Note sends them to its agent as above, and Comment makes them your
/// reply on GitHub, into your review ([Backend.commentOnGitHub]), the
/// thread's one draft.
///
/// It's the one composer, its card's (review.md, *Round 6*'s *A note's
/// card*): at rest one row, Reply…; once you're in it, its foot opens
/// under its words ([CardFoot]), with the clip, the suggestion where its
/// lines on the new side take one ([SuggestedLines]), and its buttons:
/// Draft comment where it drafts, then Reply, or on Comment Start a
/// review, Add review comment once a review waits. Its placeholder says
/// where its words go, and no words stand under it. Preview on its card's
/// head shows its words as the thread will draw them ([BoxPreview]).
class _NoteField extends ConsumerWidget {
  const _NoteField({
    required this.page,
    required this.box,
    required this.note,
    required this.open,
    this.github,
    this.drafts = false,
    this.draft,
    this.inCard = true,
  });

  final PageId page;

  /// The key its words are kept by: its thread's, [noteBoxOf] or
  /// [threadBoxOf], one for each thread wherever its card stands.
  final KeptBox box;

  /// Its note, as `n3`; none for GitHub's thread with no words of yours in
  /// it yet.
  final String? note;
  final bool open;

  /// GitHub's thread it's in, by its first comment's id.
  final int? github;

  /// Whether its thread holds a draft for GitHub, where Draft comment
  /// stands in its foot.
  final bool drafts;

  /// The draft for GitHub that stands in its thread, by its entry's id;
  /// none before it's asked for, or once it went.
  final String? draft;

  /// Whether it's the box of a thread's card or sheet, a review's the one
  /// composer with its foot; else a draft edited where it stands, as your
  /// review's summary is, which keeps its Send.
  final bool inCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final github = this.github;
    final note = this.note;
    final key = box;
    final ask = ref.watch(threadBoxesProvider.select((all) => all[key]));
    final draft = this.draft;
    // In GitHub's thread, its head's Note and Comment say where its words
    // go (page 88; review-r6/p3 A).
    final comments =
        github != null &&
        ref.watch(reviewBoxProvider(page)) == ReviewBox.comment;
    // Elsewhere, its Send keeps your edit of the draft you clicked Edit on
    // while that draft stands, and goes to its agent otherwise.
    final editsDraft =
        github == null &&
        note != null &&
        draft != null &&
        ref.watch(draftEditedIn(key)) == draft;
    // Emptied, it no longer edits its thread's draft.
    ref.listen(
      composerDraftsProvider.select((all) => (all[key] ?? '').trim().isEmpty),
      (_, empty) {
        if (empty) ref.read(threadBoxesProvider.notifier).doneEditing(key);
      },
    );
    final backend = ref.read(backendProvider);
    final chat = ref.watch(agentPageProvider(page).select((row) => row?.chat));
    final agent = chat == null ? null : ref.watch(agentNameProvider(chat));
    final previewing = ref.watch(
      boxPreviewsProvider.select((all) => all.contains(key)),
    );
    // A review waits once anything does for Post review (S516).
    final waits = comments && reviewWaits(ref, page);
    final suggested = SuggestedLines.of(context)?.text;
    // A review thread's box is the one composer, its card's; a page's
    // elsewhere keeps its Send, as a draft edited in place does (review.md,
    // *Round 6*'s *A note's card*).
    final composes =
        inCard &&
        ref.watch(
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
      final boxes = ref.read(threadBoxesProvider.notifier);
      final goings = ref.read(goingProvider.notifier);
      final acts = ref.read(actsProvider.notifier);
      final previews = ref.read(boxPreviewsProvider.notifier);
      final from = ref.read(draftSyncProvider).sending(key);
      // The box emptied as its words went, which ended its edit of a
      // draft: once they're taken, it may edit another you opened since,
      // which stays.
      if (comments) {
        // GitHub takes a reply's words alone: what you attached comes back
        // to the box with them.
        if (images.isNotEmpty) {
          throw const Refused('a comment on GitHub takes words alone');
        }
        // On its way until the page's thread holds the draft it made, an
        // answer lost on the way sent again under its id, which the server
        // takes once, a Comment from another device since standing (A347).
        await goings.send(
          unshownGoing(key),
          (sendId) => from(
            (box) => backend.commentOnGitHub(
              page,
              github,
              kept.text,
              sendId: sendId,
              box: box,
            ),
          ),
          landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
        );
      } else if (editsDraft) {
        try {
          // As Comment goes (A347).
          await goings.send(
            unshownGoing(key),
            (sendId) => from(
              (box) => backend.editDraft(
                page,
                note,
                kept.text,
                sendId: sendId,
                box: box,
              ),
            ),
            landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
          );
        } catch (_) {
          // Its words come back to the box ([MessageBox.onSend]), still
          // your edit of the draft.
          boxes.editsAgain(key, draft);
          rethrow;
        }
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
            (sendId) => note == null && github != null
                ? from(
                    (box) => backend.noteOnGitHub(
                      page,
                      github,
                      kept.text,
                      draft: false,
                      images: images,
                      chips: kept.chips,
                      sendId: sendId,
                      box: box,
                    ),
                  )
                : from(
                    (box) => backend.writeInPageNote(
                      page,
                      note ?? '',
                      kept.text,
                      images: images,
                      chips: kept.chips,
                      sendId: sendId,
                      box: box,
                    ),
                  ),
            landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
            words: kept.text,
            images: images,
            chips: kept.chips,
          ),
        );
      }
      previews.done(key);
    }

    Future<void> askDraft() async {
      // Its words go as you click, as Send's do, so what you write while
      // the server takes them stays in the box. They stay out of it until
      // the server takes them, an answer lost on the way sent again under
      // its id, and come back only as the server refuses them, or as their
      // answer is lost where they can't go again (A338).
      final composer = ref.read(composerDraftsProvider.notifier);
      final words = (ref.read(composerDraftsProvider)[key] ?? '').trim();
      final goings = ref.read(goingProvider.notifier);
      final from = ref.read(draftSyncProvider).sending(key);
      composer.sent(key);
      try {
        // On its way in the one sender, as Send's words are, which goes
        // again with nothing of this card's: you may have left the review
        // by then.
        await goings.send(
          draftCommentGoing(key),
          (sendId) => note == null && github != null
              ? from(
                  (box) => backend.noteOnGitHub(
                    page,
                    github,
                    words,
                    draft: true,
                    sendId: sendId,
                    box: box,
                  ),
                )
              : from(
                  (box) => backend.askDraft(
                    page,
                    note ?? '',
                    words,
                    sendId: sendId,
                    box: box,
                  ),
                ),
          landed: (sendId, {made}) => pageEntrySent(page, sendId, made: made),
        );
      } catch (error, stack) {
        // Back ahead of what you wrote since, as a message that didn't go
        // ([ComposerDrafts.restore]).
        composer.restore(key, words);
        // With no words of yours too, as a draft asked for alone is.
        composer.notSent(key, whyNotSent(error));
        if (error is! Refused) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'ruddr',
              context: ErrorDescription('while asking for a draft'),
            ),
          );
        }
      }
    }

    final project = ref.watch(
      agentPageProvider(page).select((row) => row?.project),
    );
    return WordsForGitHub(
      project: comments || editsDraft ? project : null,
      child: MessageBox(
        draft: key,
        look: BoxLook.card,
        send: composes ? BoxSend.none : BoxSend.whileWritten,
        growsUp: false,
        typeIn: ask,
        hint: switch ((github, comments)) {
          (_?, true) => 'Write a reply for GitHub',
          (_?, false) => 'Write a note for ${agent ?? 'its agent'}',
          _ when open => 'Reply…',
          _ => 'Write here and the note opens again',
        },
        onSend: send,
        preview: composes && previewing ? BoxPreview(box: key) : null,
        foot: !composes
            ? null
            : (tools) => CardFoot(
                tools: tools,
                // GitHub takes a comment's words alone (S516).
                pictures: !comments,
                suggestion: switch (suggested) {
                  final lines? => suggestionOf(lines),
                  null => null,
                },
                buttons: [
                  if (drafts && !comments)
                    DraftCommentChip(
                      drafted: draft != null,
                      onAsk: () => unawaited(askDraft()),
                    ),
                  Button(
                    label: comments
                        ? (waits ? CardFoot.addLabel : CardFoot.startLabel)
                        : CardFoot.replyLabel,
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

/// What the box a new note on [page] is written in is known by, which keeps
/// it, through Escape and a click elsewhere, until it goes.
KeptBox newNoteDraft(PageId page) => PlaceBox(DraftPlace.page(page));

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
