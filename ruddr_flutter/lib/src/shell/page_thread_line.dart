part of 'page_pane.dart';

// The light line from a card to the element it marks (L127).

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
/// page's room, for a new note's. The margin starts [marginLeft] in, as it's
/// laid out ([AtPanesEnd]). A new [moment], as a pick takes the page to an
/// option's state, brings it in anew, from nothing (asks/p1 n3).
class PageThreadLine extends StatefulWidget {
  const PageThreadLine({
    super.key,
    required this.card,
    required this.cards,
    required this.places,
    required this.element,
    required this.marginLeft,
    this.sheet,
    this.sheetFirst = 0,
    this.moving,
    this.moment = 0,
    this.onGone,
  });

  final String? card;
  final ValueListenable<Map<String, Rect>> cards;
  final ValueListenable<PagePlaces?> places;
  final Rect? element;

  final double marginLeft;

  /// On the phone, where the sheet stands now, in the line's room, as [moving]
  /// tells it moves; null with the margin.
  final Rect? Function()? sheet;
  final Listenable? moving;

  /// How far down the sheet its thread's first line stands
  /// ([_sheetFirstLineIn]).
  final double sheetFirst;

  /// The moment it stands for: each new one brings it in anew.
  final int moment;

  /// Told once it has faded out, with no [card] to go from, and as it goes with
  /// what it's in: it follows [places] no more.
  final VoidCallback? onGone;

  @override
  State<PageThreadLine> createState() => _PageThreadLineState();
}

/// Where a line goes from and to, whether it rises from the sheet, and
/// whether it ends beside the ring, level, rather than up at its foot.
typedef _Ends = ({Offset from, Offset to, bool rising, bool beside});

class _PageThreadLineState extends State<PageThreadLine>
    with TickerProviderStateMixin {
  late final AnimationController _fade =
      AnimationController(vsync: this, value: widget.card == null ? 0 : 1)
        ..addStatusListener((status) {
          if (status.isDismissed && widget.card == null) widget.onGone?.call();
        });
  late final AnimationController _glide = AnimationController(
    vsync: this,
    value: 1,
  );
  late final CurvedAnimation _gliding = Motion.curved(_glide);

  /// The card it goes from, kept as it fades out, and where it went from
  /// and to as focus moved on to it, which it glides from.
  late String? _shown = widget.card;
  _Ends? _was;

  /// The room its pane has in the side panel; null in none.
  PaneRoom? _room;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = Motion.of(context);
    _fade.duration = motion.short;
    _glide.duration = motion.medium;
    _room = PaneRoom.of(context);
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
    widget.onGone?.call();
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
    final target = _endsOf(
      card,
      line,
      marginLeft: line.marginLeft + (_room?.shift ?? 0),
    );
    final was = _was;
    if (target == null || was == null || _glide.isCompleted) return target;
    final t = _gliding.value;
    return (
      from: Offset.lerp(was.from, target.from, t)!,
      to: Offset.lerp(was.to, target.to, t)!,
      rising: target.rising,
      beside: target.beside,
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

  /// How far in from the sheet's edge a line rises from it: clear of its
  /// thread's ‹ and ›, as page 9's path rises (*A thread*: 9 of 385).
  static const _sheetEdge = 9.0;

  /// Where the line for [card] goes, as [line] lays it out, its margin
  /// starting [marginLeft] in now: null while the card or its element isn't
  /// laid out, or the element reaches the card, or, on the phone, stands under
  /// the sheet.
  static _Ends? _endsOf(
    String card,
    PageThreadLine line, {
    required double marginLeft,
  }) {
    final placed = line.places.value;
    final scale = placed?.scale ?? 1;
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
        sheet.right - _sheetEdge,
        sheet.top + line.sheetFirst,
      );
      // Beside the ring, or, where the ring reaches the line's side, at
      // its foot, within its width.
      final ringRight = to.right + _ring * scale;
      final beside = ringRight < start.dx - _turn;
      final end = beside
          ? Offset(ringRight, level)
          : Offset(math.min(start.dx, to.right), to.bottom + _ringFoot * scale);
      if (end.dy >= sheet.top) return null;
      return (from: start, to: end, rising: true, beside: beside);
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
    final start = Offset(marginLeft + from.left, from.top + _firstLine);
    final end = Offset(
      math.min(to.right + _ring * scale, marginLeft - 1),
      level,
    );
    if (end.dx >= start.dx) return null;
    return (from: start, to: end, rising: false, beside: true);
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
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
          ?_room,
        ]),
        color: Palette.of(context).line2,
      ),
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
    final (:from, to: end, :rising, :beside) = line;
    // From the margin, it stays inside the page's view, under the panel's
    // bars: an element scrolled past the view's top or foot is met at that
    // edge (L109).
    final to = rising
        ? end
        : Offset(end.dx, clampDouble(end.dy, 0, size.height));
    final path = Path()..moveTo(from.dx, from.dy);
    if (rising) {
      // Up from the sheet, then level into the ring beside it, as page 9's
      // path curves; or up into its foot.
      final rise = from.dy - to.dy;
      path.cubicTo(
        from.dx,
        from.dy - rise / 2,
        beside ? from.dx : to.dx,
        beside ? to.dy : to.dy + rise / 2,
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
