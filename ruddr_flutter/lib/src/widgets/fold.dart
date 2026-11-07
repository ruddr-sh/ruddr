import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// What arrives opens in place, and what leaves folds away in place, while
/// what's below glides (motion.md). A child opens; null folds the last one
/// away. One that had opened keeps its top as it folds, or its foot under a
/// [RestsOnFoot], so that what it shows stays where it was either way.
class Fold extends StatefulWidget {
  const Fold({super.key, this.child});

  final Widget? child;

  @override
  State<Fold> createState() => _FoldState();
}

/// Tells the folds under it that their column rests on its foot, as the
/// thread rests on its newest line: what's above a fold glides down as it
/// goes, so the fold keeps its foot to stay in place.
class RestsOnFoot extends InheritedWidget {
  const RestsOnFoot({super.key, required super.child});

  /// Whether the column [context] is in rests on its foot.
  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RestsOnFoot>() != null;

  @override
  bool updateShouldNotify(RestsOnFoot oldWidget) => false;
}

class _FoldState extends State<Fold> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _size;

  /// The child on show, kept while it folds away.
  Widget? _shown;

  /// Whether it keeps its foot as it folds, as one that had opened does in a
  /// column that rests on its foot. One still opening folds back the way it
  /// came, and one that opens from nothing opens as it always has.
  var _onFoot = false;

  @override
  void initState() {
    super.initState();
    _shown = widget.child;
    _controller =
        AnimationController(vsync: this, value: _shown == null ? 0 : 1)
          ..addStatusListener((status) {
            if (status.isDismissed && mounted) setState(() => _shown = null);
          });
    _size = Motion.curved(_controller);
  }

  @override
  void didUpdateWidget(Fold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = Motion.of(context).medium;
    if (widget.child != null) {
      if (_controller.isDismissed) _onFoot = false;
      _shown = widget.child;
      _controller.forward();
    } else {
      if (_controller.isCompleted) _onFoot = RestsOnFoot.of(context);
      _controller.reverse();
      // Under reduced motion the reverse ends at once, and a controller that
      // started open never reported it open, so its listener hears nothing.
      if (_controller.isDismissed) _shown = null;
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    if (shown == null) return const SizedBox.shrink();
    return SizeTransition(
      sizeFactor: _size,
      alignment: _onFoot ? Alignment.bottomLeft : Alignment.topLeft,
      child: shown,
    );
  }
}
