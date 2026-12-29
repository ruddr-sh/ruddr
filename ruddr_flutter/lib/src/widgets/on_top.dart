import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'once_moved.dart';

/// A place of the phone that others open over, [child]: a screen, a sheet, or
/// the screens as a whole, which a picture opened whole stands over.
///
/// What a field or the words you read show over the page stays with their
/// place: the handles of a cursor or a selection, their menu and the lens
/// (L678). Flutter draws those over all there is, in the window's own overlay,
/// for as long as the field has the keys, and it keeps them under a sheet. So
/// they go as anything opens over the place, and come back once that has gone,
/// unless the keys went meanwhile.
///
/// They hear it as Flutter carries a place's themes to where it draws them,
/// so it holds for every field there, with nothing of the field's own.
class OnTop extends StatefulWidget {
  const OnTop({super.key, required this.child});

  final Widget child;

  @override
  State<OnTop> createState() => _OnTopState();
}

class _OnTopState extends State<OnTop> {
  /// Whether nothing stands over it, not even on its way out.
  final _alone = ValueNotifier(true);

  bool? _current;
  VoidCallback? _waits;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (current == _current) return;
    final first = _current == null;
    _current = current;
    _waits?.call();
    _waits = null;
    if (first) {
      _alone.value = current;
    } else if (current) {
      _waits = onceMoved(context, () => _alone.value = true);
    } else {
      // Those drawn elsewhere can't build again from this build.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _current == false) _alone.value = false;
      });
    }
  }

  @override
  void dispose() {
    _waits?.call();
    _alone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Place(
    alone: [
      ...?context.dependOnInheritedWidgetOfExactType<_Place>()?.alone,
      _alone,
    ],
    child: widget.child,
  );
}

class _Place extends InheritedTheme {
  const _Place({required this.alone, required super.child});

  /// Whether each place it's in stands alone, the outermost first.
  final List<ValueListenable<bool>> alone;

  /// A sheet opened from the place takes its themes too, and is no part of
  /// it: it's in a screen of its own, as nothing in the window's overlay is.
  @override
  Widget wrap(BuildContext context, Widget child) =>
      ModalRoute.of(context) == null
      ? _WhileAlone(alone: alone, child: child)
      : child;

  @override
  bool updateShouldNotify(_Place oldWidget) => false;
}

/// What a field of a place shows over the page, while the place stands alone.
class _WhileAlone extends StatelessWidget {
  const _WhileAlone({required this.alone, required this.child});

  final List<ValueListenable<bool>> alone;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(alone),
    builder: (context, child) =>
        alone.every((each) => each.value) ? child! : const SizedBox.shrink(),
    child: child,
  );
}
