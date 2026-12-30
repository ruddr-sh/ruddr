import 'package:flutter/widgets.dart';

/// Tells [child] whether it [leaves]: it left what held it, and folds away
/// where it stood ([Fold], [GlideList], [GlideColumn]). What leaves stands as
/// it stood until it has gone, so what reads for itself what it draws takes
/// nothing new from then on ([of]): a chat's row that said when it was
/// archived as it folded out of the list would change under your eyes
/// (A507). It leaves too under another that does.
class Leaving extends StatelessWidget {
  const Leaving({super.key, required this.leaves, required this.child});

  final bool leaves;
  final Widget child;

  /// Whether what builds at [context] leaves; not where nothing over it
  /// says. Asked as something new comes for it: nothing is built only
  /// because it leaves, and only what was held as it left is built again as
  /// it comes back, as a list's kept row does.
  static bool of(BuildContext context) {
    final leaves =
        context.getInheritedWidgetOfExactType<_Leaves>()?.leaves ?? false;
    if (leaves) context.dependOnInheritedWidgetOfExactType<_Leaves>();
    return leaves;
  }

  /// Whether what builds at [context] leaves, which it's built again for as it begins
  /// to and as it comes back, for what does something once for each time it's there.
  static bool follow(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Leaves>()?.leaves ?? false;

  @override
  Widget build(BuildContext context) {
    final over = context.dependOnInheritedWidgetOfExactType<_Leaves>();
    return _Leaves(leaves: leaves || (over?.leaves ?? false), child: child);
  }
}

class _Leaves extends InheritedWidget {
  const _Leaves({required this.leaves, required super.child});

  final bool leaves;

  @override
  bool updateShouldNotify(_Leaves oldWidget) => leaves != oldWidget.leaves;
}
