import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'turning.dart';
import 'whole_pixels.dart';

/// What moved a bar's reading to where it stands (A135's ruling): your own
/// action, as marking a review's change or Reset now; or a reading that
/// came on its own, as a refresh, a new head or an agent's commit.
enum ShareCause { yours, itsOwn }

/// What moved [reading] to where it stands: your own action when [yours],
/// how many of your actions that move it there have been, grew since it
/// last moved, and [ownable] lets the move be one of yours; else a reading
/// that came on its own. A reading the first build reads came on its own.
/// Two readings are the same as [same] says, else as they're equal.
ShareCause useShareCause<R>(
  R reading,
  int yours, {
  bool Function(R was, R now)? ownable,
  bool Function(R a, R b)? same,
}) {
  final last = useRef<(R, int, ShareCause)?>(null);
  final was = last.value;
  if (was != null && (same?.call(was.$1, reading) ?? was.$1 == reading)) {
    return was.$3;
  }
  final cause =
      was != null &&
          yours != was.$2 &&
          (ownable == null || ownable(was.$1, reading))
      ? ShareCause.yours
      : ShareCause.itsOwn;
  last.value = (reading, yours, cause);
  return cause;
}

/// A bar filled to its share (app.css's `.bar`): the well, lined, and its
/// [share] of its length filled from its start in [fill], or plain, empty
/// while there is none; [height] tall. A window's bar in Providers stands
/// on it with its pace mark (`MachineBar`), and a review's progress draws
/// it 4 tall (page 4's `.rsum .bar`; A135). A fill of parts one after the
/// other, as Claude's subscriptions' rooms in Providers' combined row
/// (subscriptions.md, p2 A), has a line of the page's ground at each of its
/// [splits] it reaches past, where one part ends and the next begins.
///
/// Whether a new share moves depends on its [cause], wherever the bar
/// stands (A135's ruling): one your own action brought fills to it over
/// Motion.short, as a fill does, at once under reduced motion; one that
/// came on its own stands at once, in the frame its figure changes
/// (motion.md: no motion on figures that refresh on their own).
class ShareBar extends StatefulWidget {
  const ShareBar({
    super.key,
    required this.share,
    required this.cause,
    this.fill,
    this.height = 6,
    this.splits = const [],
    this.sweeps = false,
  });

  /// How much of it is filled, from 0 to 1; null for none.
  final double? share;
  final ShareCause cause;

  /// Where one part of its fill ends and the next begins, from 0 to 1 of
  /// its length; none for a fill of one part.
  final List<double> splits;

  /// Whether a light goes over what it filled, again and again, as while what
  /// it measures is under way (design page 138's `.mtr`): none under reduced
  /// motion ([Motion.sweep]).
  final bool sweeps;

  /// How wide the line between two parts is (the page's `.seg + .seg`).
  static const _split = 2.0;

  /// What it fills in; plain without one.
  final Color? fill;
  final double height;

  @override
  State<ShareBar> createState() => _ShareBarState();
}

class _ShareBarState extends State<ShareBar>
    with SingleTickerProviderStateMixin {
  // At rest, it has filled to its share.
  late final _glide = AnimationController(vsync: this, value: 1);
  late double _from = _shareOf(widget);
  late double _to = _from;

  static double _shareOf(ShareBar bar) => (bar.share ?? 0).clamp(0.0, 1.0);

  /// How far it's filled now.
  double get _filled =>
      _from + (_to - _from) * Motion.curve.transform(_glide.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _glide.duration = Motion.of(context).short;
  }

  @override
  void didUpdateWidget(ShareBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final to = _shareOf(widget);
    if (to == _to) return;
    if (widget.cause == ShareCause.yours && _glide.duration != Duration.zero) {
      _from = _filled;
      _to = to;
      _glide.forward(from: 0);
    } else {
      _glide.value = 1;
      _from = _to = to;
    }
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final shape = BorderRadius.circular(Radii.round);
    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.well,
              borderRadius: shape,
              border: PixelBorder.allOf(context, color: palette.line),
            ),
          ),
          AnimatedBuilder(
            animation: _glide,
            builder: (context, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _filled,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.fill ?? palette.ink3,
                  borderRadius: shape,
                ),
                child: widget.sweeps ? const _Sweep() : null,
              ),
            ),
          ),
          if (widget.splits.isNotEmpty)
            AnimatedBuilder(
              animation: _glide,
              builder: (context, _) => LayoutBuilder(
                builder: (context, room) => Stack(
                  children: [
                    for (final split in widget.splits)
                      if (split > 0 && split < _filled)
                        Positioned(
                          left: split * room.maxWidth,
                          top: 0,
                          bottom: 0,
                          width: ShareBar._split,
                          child: ColoredBox(color: palette.page),
                        ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The light that goes over a bar's fill ([ShareBar.sweeps]), from past its
/// start to past its end.
class _Sweep extends StatelessWidget {
  const _Sweep();

  static const _light = LinearGradient(
    colors: [Color(0x00FFFFFF), Color(0x8CFFFFFF), Color(0x00FFFFFF)],
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.round),
    child: LoopRounds(
      going: true,
      every: (motion) => motion.sweep,
      builder: (context, round, child) => FractionalTranslation(
        translation: Offset(2 * Motion.curve.transform(round) - 1, 0),
        child: child,
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(gradient: _light),
        child: SizedBox.expand(),
      ),
    ),
  );
}
