import 'dart:async';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/widgets.dart';

import '../theme/motion.dart';
import 'fold.dart';

/// A row a swipe across takes away, as a live page's in the phone's sheet
/// of a chat's open pages (motion.md, *Phone*: "a swiped row or option
/// follows the finger, then settles or folds"; A93): it follows the finger
/// one to one, and let go past half its width, or flung its way, it tells
/// [onGone] at once, as motion never delays an action, and goes on out on
/// the app's one curve as it folds away in place, what's below gliding up,
/// taking no touch on its way; then it tells [onFolded], for the list that
/// kept it as it folded to let it go. Let go short of that, it settles
/// back. A screen reader has [label] as its action instead.
class SwipeAway extends StatefulWidget {
  const SwipeAway({
    super.key,
    required this.label,
    required this.onGone,
    required this.onFolded,
    required this.child,
  });

  final String label;
  final VoidCallback onGone;
  final VoidCallback onFolded;
  final Widget child;

  /// How fast a swipe let go goes on out, however far it went, in logical
  /// pixels a second.
  static const flung = 700.0;

  /// The side a swipe let go [at], from -1 to 1 of its width, at [velocity]
  /// toward the positive side in logical pixels a second, goes on out
  /// toward: its own past half its width, or the one it was [flung] toward
  /// from rest or its own way; 0 short of that, where it settles back. Home's
  /// swipe across its list decides by it too.
  static double sideOf({required double at, required double velocity}) {
    final flung =
        velocity.abs() >= SwipeAway.flung &&
        (at == 0 || velocity.sign == at.sign);
    if (flung) return velocity.sign;
    return at.abs() > .5 ? at.sign : 0;
  }

  @override
  State<SwipeAway> createState() => _SwipeAwayState();
}

class _SwipeAwayState extends State<SwipeAway> with TickerProviderStateMixin {
  /// Where it is across, as a part of its width, from -1 to 1.
  late final _across = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );

  /// How much of its height it keeps, as it folds away.
  late final _height = AnimationController(vsync: this, value: 1);
  late final _fold = Motion.curved(_height);

  var _going = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _height.duration = Motion.of(context).medium;
  }

  @override
  void dispose() {
    _fold.dispose();
    _height.dispose();
    _across.dispose();
    super.dispose();
  }

  void _follow(DragUpdateDetails details) {
    if (_going) return;
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    _across.value += (details.primaryDelta ?? 0) / width;
  }

  void _let(DragEndDetails details) {
    if (_going) return;
    final side = SwipeAway.sideOf(
      at: _across.value,
      velocity: details.primaryVelocity ?? 0,
    );
    if (side != 0) {
      _go(side);
    } else {
      unawaited(
        _across.animateTo(
          0,
          duration: Motion.of(context).medium,
          curve: Motion.curve,
        ),
      );
    }
  }

  /// Goes on out toward [side] as it folds away, both at once, within
  /// motion.md's limit, telling it's gone as it sets off, and that it has
  /// folded once it has.
  void _go(double side) {
    setState(() => _going = true);
    final out = Future.wait([
      _across.animateTo(
        side,
        duration: Motion.of(context).medium,
        curve: Motion.curve,
      ),
      _height.reverse(),
    ]);
    widget.onGone();
    unawaited(
      out.then((_) {
        if (mounted) widget.onFolded();
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: _going
        ? null
        : {CustomSemanticsAction(label: widget.label): () => _go(1)},
    child: IgnorePointer(
      ignoring: _going,
      child: FoldTransition(
        sizeFactor: _fold,
        alignment: Alignment.topCenter,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            if (!_going) _across.stop();
          },
          onHorizontalDragUpdate: _follow,
          onHorizontalDragEnd: _let,
          child: AnimatedBuilder(
            animation: _across,
            builder: (context, row) => FractionalTranslation(
              translation: Offset(_across.value, 0),
              child: row,
            ),
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}
