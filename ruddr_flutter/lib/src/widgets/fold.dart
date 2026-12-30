import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'leaving.dart';
import 'out_of_sight.dart';

/// What arrives opens in place, and what leaves folds away in place, while
/// what's below glides (motion.md). A child opens; null folds the last one
/// away. It keeps its top as it opens or folds, or its foot under a
/// [RestsOnFoot], so that what it shows stays where it is either way; across
/// a row, as [axis] has it, it keeps its start, and what follows glides.
/// One that [slides] brings what it shows down instead, and one that [fades]
/// fades it in as it opens and out as it folds. Open, it cuts what it shows
/// at its edges, unless it [cutsOpen] not. One that [keeps] what it folded
/// away holds it built, still and out of sight, until it opens again. One
/// that [glides] not opens or folds at once. What it shows stands as it stood
/// while it folds away ([Leaving]).
class Fold extends StatefulWidget {
  const Fold({
    super.key,
    this.child,
    this.axis = Axis.vertical,
    this.corner = false,
    this.slides = false,
    this.fades = false,
    this.cutsOpen = true,
    this.keeps = false,
    this.takesKeys = false,
    this.glides = true,
  });

  final Widget? child;

  /// The way it opens and folds: down, or across a row.
  final Axis axis;

  /// Whether, across a row, it opens and folds down too, from its top corner:
  /// a row as tall as what it shows then closes up as it folds, and not all
  /// at once as it has gone. For one that [cutsOpen] not.
  final bool corner;

  /// Whether what it shows slides down from under what's above it as it
  /// opens, its foot first, and slides back up under it as it folds, rather
  /// than showing in its place as it opens (motion.md, *The state and the
  /// team strip*). Down only.
  final bool slides;

  /// Whether what it shows fades in as it opens and out as it folds, as a
  /// rail's view's parts do around its list (motion.md, *Rail views*).
  final bool fades;

  /// Whether, open, it cuts what it shows at its edges, as it does while it
  /// opens or folds. One that doesn't lets it draw whole, as a box's edge on
  /// a fraction of a pixel is, as [FoldTransition] does. Not where it
  /// [slides].
  final bool cutsOpen;

  /// Whether what it folded away stays built once folded, still and out of
  /// sight: nothing in it moves, takes a tap, paints, or hears of what it
  /// shows changing ([TickerMode], under which a consumer's providers
  /// wait), so that it costs nothing while folded; and it opens again as it
  /// stood, building none of it anew (A181). The rail keeps what each of
  /// its views leaves out, as it goes between Chats and Projects, none of
  /// it taking keys: what it keeps keeps its focus ([OutOfSight] with no
  /// [OutOfSight.excludesFocus]), so that the fold rests as it ends, unless
  /// it [takesKeys].
  final bool keeps;

  /// Whether what it [keeps] can take keys, as Files' tree's Find does: it
  /// lets them go once folded ([OutOfSight.excludesFocus]).
  final bool takesKeys;

  /// Whether it opens or folds over its time, else at once, as where what
  /// holds it moves already, laid out from the start as it comes to rest.
  final bool glides;

  @override
  State<Fold> createState() => _FoldState();
}

/// Tells what opens or folds under it that its column rests on its foot, as
/// the thread rests on its newest line (motion.md, The thread): what's above
/// glides as something opens or folds there, so each keeps its foot and stays
/// where it is. Elsewhere each keeps its top.
class RestsOnFoot extends InheritedWidget {
  const RestsOnFoot({super.key, required super.child});

  /// Whether the column [context] is in rests on its foot.
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RestsOnFoot>() != null;

  /// The edge what opens or folds at [context] keeps: its foot under a
  /// [RestsOnFoot], its top elsewhere.
  static Alignment alignmentOf(BuildContext context) =>
      of(context) ? Alignment.bottomLeft : Alignment.topLeft;

  @override
  bool updateShouldNotify(RestsOnFoot oldWidget) => false;
}

class _FoldState extends State<Fold> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _size;

  /// The child on show, kept while it folds away.
  Widget? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.child;
    _controller =
        AnimationController(vsync: this, value: _shown == null ? 0 : 1)
          ..addStatusListener((status) {
            if (status.isDismissed && mounted) setState(_fold);
          });
    _size = Motion.curved(_controller);
  }

  @override
  void didUpdateWidget(Fold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = Motion.of(context).medium;
    if (!widget.glides) {
      _controller.value = widget.child == null ? 0 : 1;
    }
    if (widget.child != null) {
      _shown = widget.child;
      _controller.forward();
    } else {
      _controller.reverse();
      // Under reduced motion the reverse ends at once, and a controller that
      // started open never reported it open, so its listener hears nothing.
      if (_controller.isDismissed) _fold();
    }
  }

  /// It folded away: what it showed goes, or, kept, stays as it stood.
  void _fold() {
    if (!widget.keeps) _shown = null;
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stands = switch (_shown) {
      final shown? => Leaving(leaves: widget.child == null, child: shown),
      null => null,
    };
    final kept = switch (stands) {
      // Folded, still and out of sight: around it either way, so that it is
      // never built anew.
      final shown? when widget.keeps => OutOfSight(
        hidden: widget.child == null && _controller.isDismissed,
        excludesFocus: widget.takesKeys,
        child: shown,
      ),
      final shown => shown,
    };
    final shown = switch (kept) {
      final shown? when widget.fades => FadeTransition(
        opacity: _size,
        child: shown,
      ),
      final shown => shown,
    };
    if (shown == null) return const SizedBox.shrink();
    final alignment = switch (widget.axis) {
      // Its foot at the fold's, which brings what's above it down.
      Axis.vertical when widget.slides => Alignment.bottomLeft,
      Axis.vertical => RestsOnFoot.alignmentOf(context),
      Axis.horizontal when widget.corner => AlignmentDirectional.topStart,
      Axis.horizontal => AlignmentDirectional.centerStart,
    };
    if (!widget.cutsOpen && !widget.slides) {
      return FoldTransition(
        sizeFactor: _size,
        axis: widget.axis,
        corner: widget.corner,
        alignment: alignment,
        child: shown,
      );
    }
    return SizeTransition(
      sizeFactor: _size,
      axis: widget.axis,
      alignment: alignment,
      child: shown,
    );
  }
}

/// A [SizeTransition] that cuts what it holds only while it opens or folds.
/// Open, what it holds may draw past its edges, as a line's ground under the
/// pointer does (the chat page's `.fl .info.hov`), or a chip on a message's
/// first line, a little taller than the line, its border (L325).
///
/// With [fixedCrossAxisSizeFactor], it is that many times as wide as what it
/// holds, as a block of a message opens at its own width; else as wide as
/// it may be. Across a row, as [axis] has it, the same goes of its height,
/// unless it folds to its [corner], its height with its width.
class FoldTransition extends SizeTransition {
  const FoldTransition({
    super.key,
    required super.sizeFactor,
    this.corner = false,
    super.axis,
    super.alignment,
    super.fixedCrossAxisSizeFactor,
    super.child,
  });

  /// Whether, across a row, it folds down too ([Fold.corner]).
  final bool corner;

  @override
  Widget build(BuildContext context) {
    final shown = sizeFactor.value;
    final open = math.max(shown, 0.0);
    final across = axis == Axis.horizontal;
    // The same ClipRect at rest, cutting nothing, so that what it holds keeps
    // its place in the tree, and its state, as it comes to rest.
    return ClipRect(
      clipBehavior: shown < 1 ? Clip.hardEdge : Clip.none,
      child: Align(
        alignment: alignment ?? AlignmentDirectional.centerStart,
        widthFactor: across ? open : fixedCrossAxisSizeFactor,
        heightFactor: across && !corner ? fixedCrossAxisSizeFactor : open,
        child: child,
      ),
    );
  }
}
