import 'package:flutter/widgets.dart';

import '../theme/motion.dart';

/// What arrives opens in place, and what leaves folds away in place, while
/// what's below glides (motion.md). A child opens; null folds the last one
/// away.
class Fold extends StatefulWidget {
  const Fold({super.key, this.child});

  final Widget? child;

  @override
  State<Fold> createState() => _FoldState();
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
            if (status.isDismissed && mounted) setState(() => _shown = null);
          });
    _size = Motion.curved(_controller);
  }

  @override
  void didUpdateWidget(Fold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = Motion.of(context).medium;
    if (widget.child != null) {
      _shown = widget.child;
      _controller.forward();
    } else {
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
      alignment: Alignment.topLeft,
      child: shown,
    );
  }
}
