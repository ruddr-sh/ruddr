import 'package:flutter/widgets.dart';

import 'key_stops.dart' show HeardStop, KeysWithin;

/// A row that isn't pressed itself, as a paired phone's: what it has, as its
/// Unpair, shows while the pointer rests on it, and while the keyboard is on it
/// or in it, which [onRest] is told alike. In a list the keyboard stops at it
/// whole, and goes on by the arrows through what it has, or to its menu
/// ([KeyStops]; A696).
class RestedRow extends StatefulWidget {
  const RestedRow({
    super.key,
    this.isRow = true,
    this.onRest,
    required this.child,
  });

  /// Whether the keyboard stops at it: not at what a row stands in, which only
  /// shows more while that has the keyboard, as a subscription round its head.
  final bool isRow;

  /// Told as the pointer or the keyboard comes, and once neither is there; none
  /// for a row that has only its menu.
  final ValueChanged<bool>? onRest;

  final Widget child;

  @override
  State<RestedRow> createState() => _RestedRowState();
}

class _RestedRowState extends State<RestedRow> implements KeysWithin {
  var _over = false;
  var _keyed = false;

  @override
  bool get keyIsRow => widget.isRow;

  @override
  void keysWithin({required bool within}) => _rests(() => _keyed = within);

  void _rests(VoidCallback turns) {
    final was = _over || _keyed;
    turns();
    final rests = _over || _keyed;
    if (mounted && rests != was) widget.onRest?.call(rests);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _rests(() => _over = true),
    onExit: (_) => _rests(() => _over = false),
    child: HeardStop(child: widget.child),
  );
}
